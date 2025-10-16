# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a GossipSub simulation framework for testing Ethereum attestation propagation using the Shadow discrete-event network simulator. The project simulates libp2p GossipSub networks with realistic network conditions and Ethereum consensus-specs parameters.

## Architecture

### Core Components

- **topology/**: Network topology generation
  - **topology.go**: Topology data structures and JSON serialization
  - **generators.go**: Three topology generators (mesh, tree, random-regular)
  - **gen/main.go**: CLI tool for generating topology files

- **gossipsub/**: GossipSub simulation binary
  - **main.go**: Simulation entry point using go-libp2p-pubsub
  - Implements Ethereum consensus-specs GossipSub parameters
  - Uses deterministic peer IDs for reproducibility
  - All nodes publish one message each (N nodes → N messages total)

- **network_graph.py**: Shadow configuration generator
  - Generates realistic network graphs with global latencies
  - Distributes nodes across geographic locations
  - Creates Shadow YAML configuration files

- **test_results.py**: Test harness for simulation validation
  - Parses Shadow logs to verify message delivery
  - Checks that all nodes received the message
  - Used in CI tests

- **plot_propagation.py**: Message propagation visualization
  - Parses Shadow logs to extract message reception timestamps
  - Plots average messages per node over time
  - Generates message_propagation.png

- **shadow.template.yaml**: Shadow configuration template

- **pyproject.toml**: Python project configuration
  - Defines Python dependencies (networkx, pyyaml, matplotlib)
  - Managed by uv package manager
  - Requires Python 3.12+

## Development Commands

### Python Environment

The project uses `uv` for Python dependency management:

```bash
# Install uv (if not already installed)
curl -LsSf https://astral.sh/uv/install.sh | sh

# Dependencies are automatically managed when running Python scripts via uv
# The Makefile uses "uv run" to execute Python scripts with proper dependencies
```

Python dependencies defined in `pyproject.toml`:
- `networkx` - Graph generation and network topology
- `pyyaml` - YAML configuration parsing
- `matplotlib` - Message propagation visualization

## Development Commands

### Make Commands (Primary Interface)
```bash
make help                # Show all available commands
make all                 # Build, run simulation, test, and plot (default)
make build               # Build GossipSub binary
make build-topology-gen  # Build topology generator
make generate-topology   # Generate topology file
make generate-config     # Generate Shadow configuration
make run-sim             # Run complete Shadow simulation
make test                # Test simulation results
make plot                # Plot message propagation over time
make clean               # Clean build artifacts and results
```

### Configuration Variables
```bash
# Topology settings
NODE_COUNT=10            # Number of nodes (default: 10)
TOPOLOGY_TYPE=random-regular  # mesh, tree, or random-regular (default: random-regular)
PEER_COUNT=4             # Peer count for random-regular (default: 4)
BRANCHING=2              # Branching factor for tree (default: 2)

# Simulation settings
MSG_SIZE=256             # Message size in bytes (default: 256)
PROGRESS=false           # Show Shadow progress bar (default: false)
LOG_LEVEL=info           # Log level (default: info)

# Examples
make run-sim NODE_COUNT=20 MSG_SIZE=512
make run-sim TOPOLOGY_TYPE=mesh NODE_COUNT=10
make run-sim TOPOLOGY_TYPE=tree NODE_COUNT=31 BRANCHING=2
make plot NODE_COUNT=10  # Generate propagation plot after simulation
```

### Direct Commands

**Go commands:**
```bash
# Build topology generator
cd topology/gen && go build -o topology-gen

# Generate topology
./topology-gen -type random-regular -nodes 10 -degree 4 -output topology.json

# Build GossipSub simulation
cd gossipsub && go build -o gossipsub
```

**Python commands (via uv):**
```bash
# Generate Shadow configuration
uv run network_graph.py 10 256 topology.json

# Test results
uv run test_results.py 10

# Plot message propagation
uv run plot_propagation.py 10
```

**Shadow simulation:**
```bash
# Run Shadow simulator (requires shadow-gossipsub.yaml)
shadow shadow-gossipsub.yaml
```

## Simulation Workflow

1. **Topology Generation**
   - Makefile generates topology.json using topology-gen
   - Three supported types: mesh, tree, random-regular
   - Topology defines peer connectivity (not GossipSub mesh)

2. **Shadow Configuration Generation**
   - network_graph.py creates shadow-gossipsub.yaml and graph.gml
   - Simulates realistic global network with latencies
   - Node types: supernodes (1024 Mbps) and fullnodes (50 Mbps)
   - Geographic distribution: Australia, Europe, Asia, Americas, Africa

3. **GossipSub Simulation**
   - Each node loads topology and creates libp2p host
   - Deterministic peer IDs (seed-based key generation)
   - All nodes start synchronized at 2000/01/01 00:02:00
   - Every node publishes one message after network stabilization
   - All nodes receive and log all messages (N messages for N nodes)
   - GossipSub manages mesh independently from topology connections

4. **Result Validation**
   - test_results.py parses Shadow logs
   - Verifies all nodes received all N messages
   - Reports pass/fail for each node

## GossipSub Parameters

The simulation uses Ethereum consensus-specs parameters:

| Parameter | Value | Description |
|-----------|-------|-------------|
| D | 8 | Target mesh size |
| Dlo | 6 | Lower bound on mesh size |
| Dhi | 12 | Upper bound on mesh size |
| Dlazy | 6 | Gossip target (lazy push) |
| Heartbeat | 700ms | Heartbeat interval |
| Fanout TTL | 60s | Time-to-live for fanout peers |
| History Length | 6 | Message cache windows |
| History Gossip | 3 | Windows to gossip about |

*Source: [Ethereum consensus-specs](https://github.com/ethereum/consensus-specs/blob/master/specs/phase0/p2p-interface.md)*

## Topology Types

### Mesh (Full Connectivity)
- Every node connects to every other node
- N nodes → N(N-1)/2 edges
- High connectivity, low diameter
- Example: `make run-sim TOPOLOGY_TYPE=mesh NODE_COUNT=10`

### Tree (Hierarchical)
- Nodes organized in tree structure with branching factor
- N nodes → N-1 edges
- Low connectivity, high diameter
- Example: `make run-sim TOPOLOGY_TYPE=tree NODE_COUNT=31 BRANCHING=2`

### Random-Regular (Uniform Degree)
- All nodes have same degree (number of connections)
- Pseudo-random connections with deterministic seed
- Balanced connectivity and diameter
- Example: `make run-sim TOPOLOGY_TYPE=random-regular NODE_COUNT=20 PEER_COUNT=4`

## Key Implementation Details

### Deterministic Peer IDs
All peer IDs are deterministic based on node ID using a simple PRNG:
```go
func deterministicRandSource(seed int) io.Reader
```
This ensures reproducible simulations across runs.

### Shadow Timing Synchronization
- All nodes wait until 2000/01/01 00:02:00 before publishing
- 3-second initialization period for all nodes
- Network stabilization period for peer discovery
- Synchronized start ensures consistent latency measurements

### Topology vs GossipSub Mesh
- **Topology connections**: Defined by topology.json, establishes TCP connections
- **GossipSub mesh**: Managed by GossipSub protocol, subset of topology connections
- GossipSub uses topology connections to build and maintain its mesh overlay

### All-to-All Message Propagation
Each simulation has all nodes publish one message:
- Every node publishes exactly one message
- Each node should receive N messages (one from each node)
- Tests complete network propagation and GossipSub mesh
- Easy to validate: all nodes should receive exactly N messages

## CI/CD Testing

The project includes GitHub Actions CI with:

### Jobs
1. **Test and Build** (Go 1.23, 1.24)
   - Build all components
   - Check code formatting

2. **Shadow GossipSub Simulation**
   - 10 nodes, random-regular topology, degree 4
   - Validates 100% message delivery
   - Uploads logs on failure

### Running Locally
```bash
# Run the same test as CI
make all
```

## Important Notes

### Code Style
- Follow Go conventions
- Run `go fmt ./...` before committing
- Keep comments clear and concise

### Shadow Logs
- Located in `shadow.data/hosts/node*/`
- stdout: Empty (libp2p logs to stderr)
- stderr: Application logs
- shimlog: Shadow internal logs

### Troubleshooting
- **"Topology file is required"**: Makefile generates this automatically
- **"cannot find binary path"**: Check gossipsub/gossipsub exists
- **Shadow simulation hangs**: Check Shadow version (requires v3.2.0)
- **All nodes didn't receive message**: Check Shadow logs for connection errors

## Module Structure

The project uses `github.com/ethp2p/attsim` with key dependencies:
- go-libp2p v0.41.1
- go-libp2p-pubsub v0.15.0
- go-log/v2 v2.8.2

## Related Projects

- [eth-ec-broadcast](https://github.com/ethp2p/eth-ec-broadcast) - Parent project with erasure coding
- [Shadow](https://shadow.github.io/) - Discrete-event network simulator
- [libp2p](https://libp2p.io/) - P2P networking stack
- [go-libp2p-pubsub](https://github.com/libp2p/go-libp2p-pubsub) - GossipSub implementation
