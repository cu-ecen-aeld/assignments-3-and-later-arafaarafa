#!/bin/bash
# Script outline to install and build kernel.
# Author: Siddhant Jajoo.

set -e
set -u

OUTDIR=/tmp/aeld
KERNEL_REPO=git://git.kernel.org/pub/scm/linux/kernel/git/stable/linux-stable.git
KERNEL_VERSION=v5.15-rc7
BUSYBOX_VERSION=1_33_1
FINDER_APP_DIR=$(realpath $(dirname $0))
ARCH=arm64
CROSS_COMPILE=aarch64-none-linux-gnu-

if [ $# -lt 1 ]
then
	echo "Using default directory ${OUTDIR} for output"
else
	OUTDIR=$1
	echo "Using passed directory ${OUTDIR} for output"
fi

mkdir -p ${OUTDIR}

cd "$OUTDIR"
if [ ! -d "${OUTDIR}/linux-stable" ]; then
    #Clone only if the repository does not exist.
	echo "CLONING GIT LINUX STABLE VERSION ${KERNEL_VERSION} IN ${OUTDIR}"
	git clone ${KERNEL_REPO} --depth 1 --single-branch --branch ${KERNEL_VERSION}
fi
if [ ! -e ${OUTDIR}/linux-stable/arch/${ARCH}/boot/Image ]; then
    cd linux-stable
    echo "Checking out version ${KERNEL_VERSION}"
    git checkout ${KERNEL_VERSION}

    # Build kernel steps
    make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} mrproper
    make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} defconfig
    make -j4 ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} all
    make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} modules
    make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} dtbs
    cp ${OUTDIR}/linux-stable/arch/${ARCH}/boot/Image "$OUTDIR"
fi

echo "Adding the Image in outdir"

echo "Creating the staging directory for the root filesystem"
cd "$OUTDIR"
if [ -d "${OUTDIR}/rootfs" ]
then
	echo "Deleting rootfs directory at ${OUTDIR}/rootfs and starting over"
    sudo rm  -rf ${OUTDIR}/rootfs
fi

# Create necessary base directories
ROOTFS_DIR="$OUTDIR/rootfs"

echo "[*] Creating root filesystem at: $ROOTFS_DIR"
mkdir "$ROOTFS_DIR"
cd "$ROOTFS_DIR"
# Create basic Linux filesystem hierarchy
mkdir -p bin conf dev etc home lib lib64 proc sbin sys tmp usr var
mkdir -p usr/bin usr/lib usr/sbin
mkdir -p var/log


cd "$OUTDIR"
if [ ! -d "${OUTDIR}/busybox" ]
then
    git clone git://busybox.net/busybox.git
    cd busybox
    git checkout ${BUSYBOX_VERSION}
    make distclean
    make defconfig
else
    cd busybox
fi



# Make and install busybox
make -j$(nproc) ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE}
make CONFIG_PREFIX="$ROOTFS_DIR" ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE} install


SYSROOT=$(${CROSS_COMPILE}gcc -print-sysroot)

echo "[*] Resolving dynamic loader..."
# Extract the program interpreter file name and copy it cleanly to /lib
${CROSS_COMPILE}readelf -a "$ROOTFS_DIR/bin/busybox" | grep "program interpreter" | awk '{print $NF}' | tr -d ']' | while read -r line;
do
    interpreter="$SYSROOT/${line}"
    if [ -f "$interpreter" ]; then
        cp "$interpreter" "$ROOTFS_DIR/lib"
        echo "  Copied loader: $interpreter -> $ROOTFS_DIR/lib"
    else
        echo "  ERROR: $interpreter not found"
        exit 1
    fi
done

echo "[*] Resolving shared libraries..."
# Extract individual needed libraries and copy them cleanly to /lib64
${CROSS_COMPILE}readelf -a "$ROOTFS_DIR/bin/busybox" | grep "Shared library" | awk -F'[][]' '{print $2}' | while read -r line;
do
    shared_lib="$SYSROOT/lib64/${line}"
    if [ -f "$shared_lib" ]; then
        cp "$shared_lib" "$ROOTFS_DIR/lib64"
        echo "  Copied library: $shared_lib -> $ROOTFS_DIR/lib64"
    else
        echo "  WARNING: $shared_lib not found"
    fi
done


ln -sf busybox "$ROOTFS_DIR/bin/sh"

cd "$ROOTFS_DIR"
sudo mknod -m 666 dev/null c 1 3
sudo mknod -m 600 dev/console c 5 1

# Clean and build the writer utility
cd "$FINDER_APP_DIR"
make clean
make ARCH=${ARCH} CROSS_COMPILE=${CROSS_COMPILE}

# Copy the finder related scripts and executables to target rootfs
cd "$FINDER_APP_DIR"
cp *.sh "$ROOTFS_DIR/home"
cp ../conf/*.txt "$ROOTFS_DIR/conf"
cp -rf conf "$ROOTFS_DIR/home"
cp writer "$ROOTFS_DIR/home"

# Chown the root directory
cd "$ROOTFS_DIR"
sudo chown -R root:root *

# Create initramfs.cpio.gz
cd "$ROOTFS_DIR"
find . | cpio -H newc -ov --owner root:root | gzip > ${OUTDIR}/initramfs.cpio.gz

echo "[*] Build Complete successfully!"