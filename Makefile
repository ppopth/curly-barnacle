# Makefile for attsim GossipSub Shadow simulation

.PHONY: all build build-topology-gen generate-topology generate-config run-sim test plot clean help check-deps

# Default parameters
NODE_COUNT ?= 10
MSG_SIZE ?= 256
TOPOLOGY_TYPE ?= random-regular
PEER_COUNT ?= 4
BRANCHING ?= 2
PROGRESS ?= false
LOG_LEVEL ?= info
ENABLE_TTE ?= false
MAX_X ?=

# Paths
TOPOLOGY_GEN_DIR = topology/gen
GOSSIPSUB_DIR = gossipsub
TOPOLOGY_FILE = topology.json

# Check dependencies
check-deps:
	@echo "Checking dependencies..."
	@which shadow > /dev/null || (echo "Error: Shadow simulator not found. Install from https://shadow.github.io/" && exit 1)
	@which uv > /dev/null || (echo "Error: uv not found" && exit 1)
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
	$(TOPOLOGY_GEN_DIR)/topology-gen -type $(TOPOLOGY_TYPE) -nodes $(NODE_COUNT) -degree $(PEER_COUNT) -branching $(BRANCHING) -output $(TOPOLOGY_FILE)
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
	@echo "Generating Shadow network configuration for $(NODE_COUNT) nodes (TTE=$(ENABLE_TTE))..."
	uv run network_graph.py $(NODE_COUNT) $(MSG_SIZE) $(TOPOLOGY_FILE) $(ENABLE_TTE)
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
	uv run test_results.py $(NODE_COUNT)

# Plot message propagation
plot:
	@echo "Plotting message propagation..."
	@if [ -n "$(MAX_X)" ]; then \
		uv run plot_propagation.py $(NODE_COUNT) --max-x $(MAX_X); \
	else \
		uv run plot_propagation.py $(NODE_COUNT); \
	fi
	@test -f message_propagation.png && echo "Plot generated: message_propagation.png" || echo "Plot generation failed"

# Clean build artifacts and simulation results
clean:
	@echo "Cleaning up..."
	rm -f $(GOSSIPSUB_DIR)/gossipsub
	rm -f $(TOPOLOGY_FILE)
	rm -f shadow-gossipsub.yaml
	rm -f graph.gml
	rm -f message_propagation.png
	rm -rf shadow.data/
	rm -f $(TOPOLOGY_GEN_DIR)/topology-gen
	@echo "Cleanup completed"

# Complete workflow: build, run, test, and plot
all: run-sim test plot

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
	@echo "  plot               - Plot message propagation over time"
	@echo "  all                - Run simulation, test, and plot (default)"
	@echo "  clean              - Clean up build artifacts and results"
	@echo "  help               - Show this help message"
	@echo ""
	@echo "Configuration variables:"
	@echo "  NODE_COUNT      - Number of nodes (default: $(NODE_COUNT))"
	@echo "  MSG_SIZE        - Message size in bytes (default: $(MSG_SIZE))"
	@echo "  TOPOLOGY_TYPE   - Topology type: mesh, tree, random-regular (default: $(TOPOLOGY_TYPE))"
	@echo "  PEER_COUNT      - Peer count for random-regular (default: $(PEER_COUNT))"
	@echo "  BRANCHING       - Branching factor for tree (default: $(BRANCHING))"
	@echo "  PROGRESS        - Show Shadow progress bar (default: $(PROGRESS))"
	@echo "  LOG_LEVEL       - Log level (default: $(LOG_LEVEL))"
	@echo "  ENABLE_TTE      - Enable TopicTableExtension (default: $(ENABLE_TTE))"
	@echo "  MAX_X           - Maximum x-axis value in ms for plot (default: auto)"
	@echo ""
	@echo "Examples:"
	@echo "  make all                                           # Run simulation, test, and plot (random-regular)"
	@echo "  make run-sim NODE_COUNT=20 MSG_SIZE=512           # Custom parameters"
	@echo "  make run-sim TOPOLOGY_TYPE=mesh NODE_COUNT=10     # Mesh topology"
	@echo "  make run-sim TOPOLOGY_TYPE=tree NODE_COUNT=31 BRANCHING=2  # Tree topology"
	@echo "  make run-sim TOPOLOGY_TYPE=random-regular PEER_COUNT=6    # Random-regular with 6 peers"
	@echo "  make run-sim ENABLE_TTE=true                      # Enable TopicTableExtension"
	@echo "  make run-sim PROGRESS=true                        # Run with progress bar"
	@echo "  make test                                          # Test existing simulation results"
	@echo "  make plot NODE_COUNT=10                            # Plot message propagation"
	@echo "  make plot NODE_COUNT=10 MAX_X=5000                 # Plot with x-axis max at 5000ms"
