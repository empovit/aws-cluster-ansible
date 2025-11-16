#!/usr/bin/env bash

set -e
set -o pipefail

# Check if version is provided
if [ -z "$1" ]; then
    echo "Usage: $0 <version>"
    echo "Example: $0 4.19.7"
    exit 1
fi

version="$1"
installer_name="openshift-install-${version}"
archive_name="openshift-install-linux-${version}.tar.gz"
base_url="https://mirror.openshift.com/pub/openshift-v4/clients/ocp"

# Get the directory where this script is located
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$script_dir"

# Check if installer already exists
if [ -f "$installer_name" ]; then
    echo "Installer $installer_name already exists"
    exit 0
fi

echo "Installer $installer_name not found, downloading..."

# Try to download the installer
download_url="${base_url}/${version}/openshift-install-linux.tar.gz"
echo "Downloading from: $download_url"

if ! curl -f -L -o "$archive_name" "$download_url"; then
    echo "Error: Failed to download installer for version $version"
    echo "Please check if the version exists at: ${base_url}/${version}/"
    rm -f "$archive_name"
    exit 1
fi

echo "Extracting installer..."
tar -xzf "$archive_name" openshift-install

echo "Renaming to $installer_name..."
mv openshift-install "$installer_name"

echo "Cleaning up archive..."
rm "$archive_name"

echo "Successfully saved $installer_name"