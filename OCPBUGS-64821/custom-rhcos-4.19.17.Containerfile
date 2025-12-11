FROM quay.io/openshift-release-dev/ocp-v4.0-art-dev@sha256:29e3563d5fc11a54ffbf7b28694f1cc3975a72e24035fca4afa44d7937e932c7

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