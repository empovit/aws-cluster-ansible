FROM quay.io/openshift-release-dev/ocp-v4.0-art-dev@sha256:06078dcc5ea8f5131c092574e4dd1fe94d9e73c627f593d2e06487f348bf2766

RUN rpm-ostree install \
    bind-utils \
    bcc-tools-0.26.0-4.el9 \
    bpftrace-0.17.0-2.el9 \
    blktrace\
    conntrack \
    crash \
    e2fsprogs \
    fio \
    gzip \
    htop \
    iotop \
    iperf3 \
    ipmitool \
    iproute \
    iputils \
    ipset \
    jq \
    libbpf-tools \
    ltrace \
    lshw \
    net-tools \
    nmap-ncat \
    numactl \
    nvme-cli \
    perf \
    rclone \
    smartmontools \
    strace \
    tcpdump \
    traceroute \
    unzip \
    vim \
    wget \
    xfsprogs \
    yq && \
    ostree container commit