#!/bin/sh

if [[ "$VERSION" != "" ]]; then
    OPENSHIFT_INSTALL="./installers/openshift-install-$VERSION"
else
    OPENSHIFT_INSTALL=openshift-install
fi

$OPENSHIFT_INSTALL destroy cluster --dir cluster/vemporop