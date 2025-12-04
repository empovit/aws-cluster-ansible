#!/bin/sh

# Accept cluster name as first argument, default to 'vemporop' for backward compatibility
CLUSTER_NAME="${1:-vemporop}"

if [[ "$VERSION" != "" ]]; then
    OPENSHIFT_INSTALL="./installers/openshift-install-$VERSION"
else
    OPENSHIFT_INSTALL=openshift-install
fi

$OPENSHIFT_INSTALL destroy cluster --dir cluster/$CLUSTER_NAME