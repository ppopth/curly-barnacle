# Makefile for attsim GossipSub Shadow simulation

.PHONY: all build build-topology-gen generate-topology generate-config run-sim test clean help check-deps

# Default parameters
NODE_COUNT ?= 10
MSG_SIZE ?= 256
TOPOLOGY_TYPE ?= random-regular
DEGREE ?= 4
BRANCHING ?= 2
PROGRESS ?= false
LOG_LEVEL ?= info

# Paths
TOPOLOGY_GEN_DIR = topology/gen
GOSSIPSUB_DIR = gossipsub
TOPOLOGY_FILE = topology.json

# Check dependencies
check-deps:
	@echo "Checking dependencies..."
	@which shadow > /dev/null || (echo "Error: Shadow simulator not found. Install from https://shadow.github.io/" && exit 1)
	@which python3 > /dev/null || (echo "Error: Python 3 not found" && exit 1)
	@python3 -c "import networkx, yaml" 2>/dev/null || (echo "Error: Install required packages: pip3 install networkx pyyaml" && exit 1)
	@echo "Dependencies OK"

# Build the topology generator
build-topology-gen:
	@echo "Building topology generator..."
	cd $(TOPOLOGY_GEN_DIR) && go build -o topology-gen
	@test -f $(TOPOLOGY_GEN_DIR)/topology-gen || (echo "Topology generator build failed" && exit 1)
	@echo "Topology generator built"

# Generate topology file
generate-topology: build-topology-gen
	@echo "Generating $(TOPOLOGY_TYPE) topology with $(NODE_COUNT) nodes..."
	$(TOPOLOGY_GEN_DIR)/topology-gen -type $(TOPOLOGY_TYPE) -nodes $(NODE_COUNT) -degree $(DEGREE) -branching $(BRANCHING) -output $(TOPOLOGY_FILE)
	@test -f $(TOPOLOGY_FILE) || (echo "Topology generation failed" && exit 1)
	@echo "Topology generated: $(TOPOLOGY_FILE)"

# Build the gossipsub simulation binary
build: check-deps
	@echo "Building GossipSub simulation binary..."
	cd $(GOSSIPSUB_DIR) && go build -o gossipsub
	@test -f $(GOSSIPSUB_DIR)/gossipsub || (echo "Build failed" && exit 1)
	@echo "Build successful"

# Generate network graph and Shadow configuration
generate-config: generate-topology
	@echo "Generating Shadow network configuration for $(NODE_COUNT) nodes..."
	python3 network_graph.py $(NODE_COUNT) $(MSG_SIZE) $(TOPOLOGY_FILE)
	@test -f shadow-gossipsub.yaml && test -f graph.gml || (echo "Config generation failed" && exit 1)
	@echo "Configuration generated"

# Run the complete Shadow simulation
run-sim: build generate-config
	@echo "Starting GossipSub Shadow simulation ($(NODE_COUNT) nodes, $(MSG_SIZE) byte message)..."
	@rm -rf shadow.data/
	shadow --progress $(PROGRESS) shadow-gossipsub.yaml
	@echo "GossipSub simulation completed"

# Test simulation results
test:
	@echo "Testing GossipSub simulation results..."
	python3 test_results.py $(NODE_COUNT)

# Clean build artifacts and simulation results
clean:
	@echo "Cleaning up..."
	rm -f $(GOSSIPSUB_DIR)/gossipsub
	rm -f $(TOPOLOGY_FILE)
	rm -f shadow-gossipsub.yaml
	rm -f graph.gml
	rm -rf shadow.data/
	rm -f $(TOPOLOGY_GEN_DIR)/topology-gen
	@echo "Cleanup completed"

# Complete workflow: build, run, and test
all: run-sim test

# Help target
help:
	@echo "attsim GossipSub Shadow Simulation"
	@echo "==================================="
	@echo ""
	@echo "Targets:"
	@echo "  check-deps         - Check required dependencies"
	@echo "  build-topology-gen - Build the topology generator"
	@echo "  generate-topology  - Generate network topology file"
	@echo "  build              - Build the GossipSub simulation binary"
	@echo "  generate-config    - Generate Shadow configuration"
	@echo "  run-sim            - Run complete Shadow simulation"
	@echo "  test               - Test simulation results"
	@echo "  all                - Run simulation and test (default)"
	@echo "  clean              - Clean up build artifacts and results"
	@echo "  help               - Show this help message"
	@echo ""
	@echo "Configuration variables:"
	@echo "  NODE_COUNT      - Number of nodes (default: $(NODE_COUNT))"
	@echo "  MSG_SIZE        - Message size in bytes (default: $(MSG_SIZE))"
	@echo "  TOPOLOGY_TYPE   - Topology type: mesh, tree, random-regular (default: $(TOPOLOGY_TYPE))"
	@echo "  DEGREE          - Node degree for random-regular (default: $(DEGREE))"
	@echo "  BRANCHING       - Branching factor for tree (default: $(BRANCHING))"
	@echo "  PROGRESS        - Show Shadow progress bar (default: $(PROGRESS))"
	@echo "  LOG_LEVEL       - Log level (default: $(LOG_LEVEL))"
	@echo ""
	@echo "Examples:"
	@echo "  make all                                           # Run simulation and test (random-regular)"
	@echo "  make run-sim NODE_COUNT=20 MSG_SIZE=512           # Custom parameters"
	@echo "  make run-sim TOPOLOGY_TYPE=mesh NODE_COUNT=10     # Mesh topology"
	@echo "  make run-sim TOPOLOGY_TYPE=tree NODE_COUNT=31 BRANCHING=2  # Tree topology"
	@echo "  make run-sim PROGRESS=true                        # Run with progress bar"
	@echo "  make test                                          # Test existing simulation results"
