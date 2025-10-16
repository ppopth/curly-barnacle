# attsim - Attestation Simulation

A GossipSub simulation framework for testing Ethereum attestation propagation using the Shadow discrete-event network simulator.

## Overview

This repository provides tools to simulate GossipSub-based peer-to-peer networks using Shadow, focusing on realistic network conditions and Ethereum consensus layer parameters.

**Key Features:**
- libp2p GossipSub implementation with Ethereum consensus-specs parameters
- Multiple network topology generators (mesh, tree, random-regular)
- Shadow discrete-event network simulation
- Deterministic peer IDs and reproducible simulations

## Prerequisites

### Required

- **Go 1.23+** - for building simulation binaries
- **Shadow** - discrete-event network simulator ([installation guide](https://shadow.github.io/docs/guide/supported_platforms.html))
- **Python 3.12+** - for configuration generation and visualization
- **uv** - Python package manager ([installation guide](https://docs.astral.sh/uv/getting-started/installation/))

```bash
# Install uv (if not already installed)
curl -LsSf https://astral.sh/uv/install.sh | sh

# Python dependencies are automatically managed by uv via pyproject.toml
# No manual installation needed - uv will handle dependencies when running scripts
```

### Verify Installation

```bash
# Check Shadow is installed
shadow --version

# Check Go is installed
go version

# Check uv is installed
uv --version
```

## Quick Start

```bash
# Run simulation with default parameters (random-regular topology, 10 nodes)
# This runs the simulation, tests results, and generates a propagation plot
make all

# Or with custom parameters
make run-sim NODE_COUNT=20 MSG_SIZE=512 TOPOLOGY_TYPE=mesh
```

## Directory Structure

```
attsim/
├── README.md              # This file
├── Makefile               # Build and run commands
├── network_graph.py       # Shadow network configuration generator
├── shadow.template.yaml   # Shadow configuration template
├── topology/              # Network topology generation
│   ├── topology.go        # Topology data structures
│   ├── generators.go      # Topology generation algorithms
│   └── gen/               # Topology generator CLI tool
│       └── main.go
└── gossipsub/             # GossipSub simulation
    └── main.go            # Simulation entry point
```

## Usage

The Makefile handles the complete workflow: topology generation, building, and running the Shadow simulation.

### Run Simulation

```bash
# Run with defaults (random-regular topology, 10 nodes, 256 byte message)
make all

# Custom node count and message size
make run-sim NODE_COUNT=20 MSG_SIZE=512

# Different topologies
make run-sim TOPOLOGY_TYPE=mesh NODE_COUNT=10
make run-sim TOPOLOGY_TYPE=tree NODE_COUNT=31 BRANCHING=2
make run-sim TOPOLOGY_TYPE=random-regular NODE_COUNT=20 PEER_COUNT=4

# With progress bar
make run-sim PROGRESS=true
```

### Makefile Targets

- `make all` - Complete workflow (build, generate topology, run simulation, test, plot)
- `make build` - Build the GossipSub binary
- `make generate-topology` - Generate topology file
- `make generate-config` - Generate Shadow configuration
- `make run-sim` - Run complete simulation
- `make test` - Test simulation results
- `make plot` - Plot message propagation over time
- `make clean` - Clean up artifacts and results
- `make help` - Show help with all options

### Topology Options

The Makefile supports three topology types:

- **mesh**: Full connectivity (all-to-all)
- **tree**: Hierarchical tree with configurable branching factor
- **random-regular**: Random graph where all nodes have the same degree

### Configuration Variables

- `NODE_COUNT` - Number of nodes (default: 10)
- `MSG_SIZE` - Message size in bytes (default: 256)
- `TOPOLOGY_TYPE` - Topology type: mesh, tree, random-regular (default: random-regular)
- `PEER_COUNT` - Peer count for random-regular (default: 4)
- `BRANCHING` - Branching factor for tree (default: 2)
- `PROGRESS` - Show Shadow progress bar (default: false)
- `LOG_LEVEL` - Log level (default: info)

## GossipSub Parameters

The simulation uses Ethereum consensus-specs parameters for realistic behavior:

| Parameter | Value | Description |
|-----------|-------|-------------|
| D | 8 | Target mesh size (number of peers) |
| Dlo | 6 | Lower bound on mesh size |
| Dhi | 12 | Upper bound on mesh size |
| Dlazy | 6 | Gossip target (lazy push) |
| Heartbeat | 700ms | Heartbeat interval |
| Fanout TTL | 60s | Time-to-live for fanout peers |
| History Length | 6 | Message cache windows |
| History Gossip | 3 | Windows to gossip about |

*Parameters from: [Ethereum consensus-specs](https://github.com/ethereum/consensus-specs/blob/master/specs/phase0/p2p-interface.md)*

## Simulation Parameters

- **Node Count**: Number of participating nodes (each node publishes one message)
- **Message Size**: Size of each message in bytes
- **Topology**: Network connection graph
- **Log Level**: debug, info, warn, error

## Development

### Building

```bash
# Build everything and run simulation
make all

# Or build components separately
make build-topology-gen  # Build topology generator
make build              # Build GossipSub binary
```

### Testing Different Configurations

```bash
# Test different node counts
make run-sim NODE_COUNT=10
make run-sim NODE_COUNT=50
make run-sim NODE_COUNT=100

# Test different topologies
make run-sim TOPOLOGY_TYPE=mesh NODE_COUNT=10
make run-sim TOPOLOGY_TYPE=tree NODE_COUNT=31
make run-sim TOPOLOGY_TYPE=random-regular NODE_COUNT=20 PEER_COUNT=6

# Test different message sizes
make run-sim MSG_SIZE=128
make run-sim MSG_SIZE=512
make run-sim MSG_SIZE=1024
```

### Viewing Results

```bash
# View all logs
cat shadow.data/hosts/node*/gossipsub.*.stdout

# View specific node logs
cat shadow.data/hosts/node0/gossipsub.*.stdout
cat shadow.data/hosts/node1/gossipsub.*.stdout

# Check for errors
grep -i error shadow.data/hosts/*/gossipsub.*.stderr

# Plot message propagation
make plot
```

### Clean Up

```bash
# Clean build artifacts and simulation results
make clean
```

## Architecture

### Simulation Workflow

1. **Topology Generation**
   - The Makefile automatically generates a topology file based on parameters
   - Supported types: mesh (full connectivity), tree (hierarchical), random-regular (uniform degree)
   - Topology saved as JSON with node connections

2. **Shadow Configuration**
   - Network graph generated with realistic global latencies (Australia, Europe, Asia, Americas, Africa)
   - Node types: supernodes (1024 Mbps) and fullnodes (50 Mbps)
   - Nodes distributed across geographic locations

3. **GossipSub Simulation**
   - Each node runs as a separate process in Shadow
   - Nodes use deterministic peer IDs for reproducibility
   - All nodes start synchronized at 2000/01/01 00:02:00
   - Every node publishes one message after network stabilization
   - All nodes receive and log all messages (N messages for N nodes)

### Topology JSON Format

```json
{
  "node_count": 10,
  "connections": [
    {"from": 0, "to": 1},
    {"from": 1, "to": 2},
    {"from": 2, "to": 3}
  ]
}
```

### Node Behavior

Each node:
1. Loads network topology from JSON file (required)
2. Creates libp2p host with deterministic peer ID
3. Joins GossipSub topic
4. Connects to peers based on topology (no random connections)
5. Publishes one message (all nodes publish)
6. Receives and logs all messages (N messages for N nodes)

**Key Features:**
- Deterministic peer IDs for reproducibility
- Shadow-aware timing (synchronized start)
- Topology-based peering (controlled network structure)
- All-to-all message propagation (N nodes → N messages each)

## License

Same as parent project.

## Related Projects

- [eth-ec-broadcast](https://github.com/ethp2p/eth-ec-broadcast) - Parent project with erasure coding improvements
- [Shadow](https://shadow.github.io/) - Discrete-event network simulator
- [libp2p](https://libp2p.io/) - Modular peer-to-peer networking stack
- [go-libp2p-pubsub](https://github.com/libp2p/go-libp2p-pubsub) - GossipSub implementation
