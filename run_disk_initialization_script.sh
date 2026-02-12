#!/bin/bash

# Define the disks to process
DISKS=("sdb" "sdc" "sdd")

# 2TB threshold in bytes (2 * 1024^4)
THRESHOLD=2199023255552

for DISK in "${DISKS[@]}"; do
    DEV="/dev/$DISK"
    
    echo "Processing $DEV..."

    # 1. Determine Partition Table Type (GPT for >= 2T)
    SIZE_BYTES=$(lsblk -b -no SIZE "$DEV" | head -1)
    
    if [ "$SIZE_BYTES" -ge "$THRESHOLD" ]; then
        LABEL="gpt"
    else
        LABEL="msdos"
    fi
    echo "Using $LABEL partition table for $DISK (Size: $SIZE_BYTES bytes)"

    # 2. Create Partition Table and a single primary partition
    # -s: script mode, -a optimal: align partitions for performance
    parted -s -a optimal "$DEV" mklabel "$LABEL"
    parted -s -a optimal "$DEV" mkpart primary ext3 0% 100%
    
    # Wait for the kernel to recognize the new partition
    udevadm settle

    # 3. Format the new partition (usually /dev/sdX1)
    PART="${DEV}1"
    echo "Formatting $PART with ext3..."
    mkfs.ext3 -F "$PART"

    # 4. Create Mount Point
    MOUNT_POINT="/media/$DISK"
    mkdir -p "$MOUNT_POINT"

    # 5. Configure Persistent Mount (fstab)
    # Get UUID for the most reliable mounting
    UUID=$(blkid -s UUID -o value "$PART")
    
    # Check if entry already exists to avoid duplicates
    if ! grep -q "$UUID" /etc/fstab; then
        echo "Adding $PART to /etc/fstab with nofail..."
        echo "UUID=$UUID $MOUNT_POINT ext3 defaults,nofail 0 2" >> /etc/fstab
    fi

    # 6. Mount the disk
    mount "$MOUNT_POINT"
    echo "Done with $DISK. Mounted at $MOUNT_POINT"
    echo "------------------------------------------"
done

# Maual fix for >2gb disks
# mkfs.ext3 /dev/sdd1
# UUID_SDD=$(blkid -s UUID -o value /dev/sdd1)
# echo "UUID=$UUID_SDD /media/sdd ext3 defaults,nofail 0 2" >> /etc/fstab
# mount /media/sdd
# ls /media/sdd

echo "All disks initialized and mounted."
lsblk
