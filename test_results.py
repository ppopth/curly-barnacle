#!/usr/bin/env python3
"""
Test script to verify Shadow simulation results for GossipSub by reading log files.
Since each simulation publishes exactly one message, this verifies that all nodes received it.

Usage: python3 test_results.py [node_count]
"""

import sys
import os
import glob
from typing import Dict

def parse_shadow_logs(node_count: int) -> Dict[int, int]:
    """
    Parse Shadow log files to extract message reception counts.

    Returns:
        - received_counts: Dict mapping node_id to number of messages received
    """
    received_counts = {}

    for node_id in range(node_count):
        node_dir = f"shadow.data/hosts/node{node_id}"
        received_count = 0

        if os.path.exists(node_dir):
            # Find stderr files (Shadow logs are in stderr for Go programs)
            stderr_files = glob.glob(f"{node_dir}/*.stderr")

            if stderr_files:
                try:
                    # Use the first stderr file found
                    log_file = stderr_files[0]

                    with open(log_file, 'r') as f:
                        for line in f:
                            # Look for "Received message" log entries
                            if "Received message" in line:
                                received_count += 1

                except Exception as e:
                    print(f"Warning: Could not read {log_file}: {e}")
            else:
                print(f"Warning: No stderr files found in {node_dir}")
        else:
            print(f"Warning: Node directory not found: {node_dir}")

        received_counts[node_id] = received_count

    return received_counts

def test_message_delivery(node_count: int) -> bool:
    """Test that all nodes received the single published message."""
    print(f"Shadow GossipSub Simulation Test Results")
    print("=" * 60)

    received_counts = parse_shadow_logs(node_count)

    all_passed = True
    total_received = 0
    expected_messages = 1  # Always 1 message per simulation

    print(f"\nMessage Delivery (Expected: {expected_messages} message per node)")
    print("-" * 60)

    for node_id in range(node_count):
        received = received_counts.get(node_id, 0)
        total_received += received

        if received == expected_messages:
            status = "✓ PASS"
        else:
            status = "✗ FAIL"
            all_passed = False

        role = " [publisher]" if node_id == 0 else ""
        print(f"Node {node_id:2d}{role:12s}: {received}/{expected_messages} messages {status}")

    print("-" * 60)
    print(f"Total messages received: {total_received}/{node_count * expected_messages}")

    print()
    if all_passed:
        print("✓ ALL TESTS PASSED: All nodes received the message")
        return True
    else:
        failed_nodes = [i for i in range(node_count) if received_counts.get(i, 0) != expected_messages]
        print(f"✗ TEST FAILED: {len(failed_nodes)} node(s) failed to receive the message")
        print(f"Failed nodes: {failed_nodes}")
        return False

def check_shadow_data_exists() -> bool:
    """Check if Shadow simulation data directory exists."""
    if not os.path.exists("shadow.data"):
        print("Error: shadow.data directory not found. Run the simulation first.")
        print("  Run: make all")
        return False

    if not os.path.exists("shadow.data/hosts"):
        print("Error: shadow.data/hosts directory not found. Simulation may have failed.")
        return False

    return True

def main():
    """Main function."""
    if len(sys.argv) < 2:
        print("Usage: python3 test_results.py [node_count]")
        print("Example: python3 test_results.py 10")
        sys.exit(1)

    try:
        node_count = int(sys.argv[1])
    except ValueError:
        print("Error: node_count must be an integer")
        sys.exit(1)

    if node_count < 1:
        print("Error: node_count must be at least 1")
        sys.exit(1)

    if not check_shadow_data_exists():
        sys.exit(1)

    success = test_message_delivery(node_count)
    sys.exit(0 if success else 1)

if __name__ == "__main__":
    main()
