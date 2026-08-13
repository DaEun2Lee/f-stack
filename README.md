# HA/TCP Integration for F-Stack

This repository contains an F-Stack version modified to support the HA/TCP FreeBSD networking stack and the HA/TCP WAN Accelerator.

The purpose of this repository is to preserve the working HA/TCP–F-Stack integration and make it reproducible on other servers.

The original F-Stack README is preserved as [`README_original.md`](./README_original.md).

## Repository Structure

The important branches are:

```text
main
├── server1-20260813
├── server2-20260813
└── integrated
```

- `server1-20260813`
  - Code used on Server 1.
- `server2-20260813`
  - Code used on Server 2.
- `integrated`
  - Integrated version of the HA/TCP + F-Stack modifications.
  - Recommended branch for reproducing the experiment on another server.

The main modified components are:

```text
freebsd/
    HA/TCP-related FreeBSD TCP/IP stack modifications

lib/Makefile
    F-Stack build changes required for the HA/TCP integration

example/wan_acc/
    WAN Accelerator adapted to run with F-Stack

scripts/apply_hatcp.sh
    Script for applying the integrated HA/TCP changes
    to another F-Stack checkout

config.server1.ini
    F-Stack configuration used for Server 1

config.server2.ini
    F-Stack configuration used for Server 2
```

## HA/TCP Integration Overview

HA/TCP is implemented in the FreeBSD TCP/IP stack.

The original HA/TCP implementation was based on FreeBSD 13.1, while the F-Stack version used during this experiment contained a different FreeBSD version.

Therefore, the HA/TCP implementation could not simply be copied into F-Stack.

The integration included:

- HA/TCP TCP migration support
- SMCP support
- HA/TCP-related socket changes
- HA/TCP TCP input/output path changes
- HA/TCP state migration structures
- F-Stack build modifications
- WAN Accelerator integration with F-Stack

Important HA/TCP-specific files include:

```text
freebsd/netinet/tcp_migration.c
freebsd/netinet/tcp_migration.h
freebsd/netinet/tcp_migration_mbuf.c
freebsd/netinet/tcp_migration_var.h
freebsd/netinet/smcp.c
freebsd/netinet/smcp.h
```

Several existing FreeBSD TCP and socket files were also modified.

## Recommended Installation Method

There are two ways to reproduce the modified environment.

### Method 1 — Clone the Integrated Repository

This is the simplest and recommended method.

```bash
cd /data

git clone https://github.com/DaEun2Lee/f-stack.git f-stack-hatcp

cd f-stack-hatcp

git switch integrated
```

This directly provides the integrated HA/TCP + F-Stack source tree.

After cloning, configure the server-specific `config.ini` and build F-Stack.

### Method 2 — Apply HA/TCP Changes to an Existing F-Stack Checkout

Use this method when a clean F-Stack repository has already been installed and only the HA/TCP modifications should be applied.

Example layout:

```text
/data/f-stack
    Clean F-Stack checkout

/data/f-stack-hatcp-source
    This repository, integrated branch
```

Clone this repository:

```bash
cd /data

git clone \
    --branch integrated \
    https://github.com/DaEun2Lee/f-stack.git \
    f-stack-hatcp-source
```

Make sure the clean F-Stack repository exists:

```bash
cd /data

git clone https://github.com/F-Stack/f-stack.git f-stack
```

The target F-Stack version should match the version used when the HA/TCP port was developed.

Then run:

```bash
/data/f-stack-hatcp-source/scripts/apply_hatcp.sh \
    /data/f-stack
```

The script applies the integrated changes to:

```text
freebsd/
lib/Makefile
example/wan_acc/
```

The script intentionally does **not** overwrite `config.ini`, because network and DPDK configuration is server-dependent.

## Verify the Applied Changes

After running `apply_hatcp.sh`:

```bash
cd /data/f-stack

git status --short
```

Check that the HA/TCP-specific files exist:

```bash
ls -l \
freebsd/netinet/smcp.c \
freebsd/netinet/smcp.h \
freebsd/netinet/tcp_migration.c \
freebsd/netinet/tcp_migration.h \
freebsd/netinet/tcp_migration_mbuf.c \
freebsd/netinet/tcp_migration_var.h
```

Check the WAN Accelerator:

```bash
ls example/wan_acc
```

## Server Configuration

`config.ini` contains server-specific F-Stack and DPDK configuration.

Do not assume that the configuration from Server 1 or Server 2 can be used unchanged on a new machine.

Example configurations are stored separately:

```text
config.server1.ini
config.server2.ini
```

For an environment equivalent to Server 1:

```bash
cp config.server1.ini config.ini
```

For an environment equivalent to Server 2:

```bash
cp config.server2.ini config.ini
```

Before running F-Stack, verify at least:

- NIC device
- DPDK-bound interface
- IP address
- port configuration
- lcore configuration
- CPU allocation

The configuration may need to be changed when using another server.

## Build F-Stack

Set the F-Stack path:

```bash
export FF_PATH=/data/f-stack
```

If this repository itself is being used directly:

```bash
export FF_PATH=/data/f-stack-hatcp
```

Set the package configuration path if required:

```bash
export PKG_CONFIG_PATH=/usr/lib64/pkgconfig:/usr/local/lib64/pkgconfig:/usr/lib/pkgconfig
```

Build the F-Stack library:

```bash
cd "$FF_PATH/lib"

make clean
make
```

After a successful build, confirm that the library exists:

```bash
ls -lh "$FF_PATH/lib/libfstack.a"
```

## Build WAN Accelerator

Move to the WAN Accelerator directory:

```bash
cd "$FF_PATH/example/wan_acc"
```

Use the Makefile corresponding to the desired HA/TCP configuration.

For example:

```bash
make -f makefile_somig
```

If a clean rebuild is required:

```bash
make -f makefile_somig clean
make -f makefile_somig
```

The exact Makefile should match the experiment configuration.

## Experiment Topology

The WAN Accelerator experiment uses the following logical path:

```text
Client
   |
   v
WAN Accelerator (MS)
   |
   v
WAN Accelerator (ES)
   |
   v
HTTP Server
```

Both MS and ES use the F-Stack-based WAN Accelerator.

The WAN Accelerator performs functions such as:

- chunking
- deduplication
- compression
- decompression
- forwarding between client-side and server-side connections

## Example WAN Accelerator Execution

Example MS execution:

```bash
sudo ./wanacc \
    -M ms \
    -S <MS_LOCAL_IP> \
    -p 3300 \
    -E <ES_IP> \
    -e 3301
```

Example ES execution:

```bash
sudo ./wanacc \
    -M es \
    -S <ES_LOCAL_IP> \
    -p 3301 \
    -E <HTTP_SERVER_IP> \
    -e 3302
```

Values must be changed according to the current test environment.

## WAN Accelerator Options

Important options include:

```text
-M    WAN Accelerator mode (ms / es)
-S    Local address
-p    Local listening port
-E    Destination address
-e    Destination port
-f    Front worker count
-b    Back worker count
-o    Feature-disable flags
```

Feature flags:

```text
-o 0x1    Disable deduplication
-o 0x2    Disable compression
```

## Branches and Reproducibility

The server-specific branches should be treated as snapshots.

```text
server1-20260813
server2-20260813
```

They preserve the code that existed on each experimental server.

New development and reproducible deployment should use:

```text
integrated
```

Avoid directly modifying the server snapshot branches unless the purpose is to preserve additional historical state.

## Temporary and Backup Files

Local backup and generated files should not be committed.

Examples:

```text
*.bak
*.save
*.swp
*before*
*.log
wanacc_fstack
```

These files are excluded from the integrated development workflow.

## Updating the Integration

When changing the HA/TCP/F-Stack integration:

```bash
git switch integrated
```

Make and test the changes.

Then:

```bash
git add <modified-files>

git commit -m "Describe the HA/TCP integration change"

git push origin integrated
```

Changes should be tested before pushing whenever they affect:

```text
freebsd/
lib/
example/wan_acc/
config.ini
```

## Original F-Stack Documentation

The upstream F-Stack documentation that originally occupied this repository's README is preserved in:

```text
README_original.md
```

Refer to that document for the original F-Stack installation, architecture, DPDK setup, and upstream usage information.

## Related Projects

HA/TCP:

```text
https://github.com/rcslab/hatcp
```

HA/TCP fork:

```text
https://github.com/DaEun2Lee/hatcp
```

Modified F-Stack repository:

```text
https://github.com/DaEun2Lee/f-stack
```
