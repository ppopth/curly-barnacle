#!/usr/bin/env python3
"""
Plot message propagation over time.

Plots the number of received messages by all nodes divided by the number of nodes
as a function of time, showing how messages propagate through the network.
"""

import sys
import os
import re
import argparse
from datetime import datetime
from typing import List, Tuple
import matplotlib.pyplot as plt
import yaml


def parse_timestamp(timestamp_str: str) -> float:
    """Convert Shadow timestamp to seconds from simulation start."""
    # Format: 2000/01/01 00:02:00.000861
    dt = datetime.strptime(timestamp_str, "%Y/%m/%d %H:%M:%S.%f")
    # Shadow starts at 2000/01/01 00:00:00.000000
    start = datetime(2000, 1, 1, 0, 0, 0)
    delta = dt - start
    return delta.total_seconds()


def parse_shadow_logs(node_count: int) -> List[Tuple[float, int]]:
    """
    Parse Shadow logs to extract message reception times.

    Returns:
        List of (timestamp, cumulative_total) tuples
    """
    events = []  # List of (timestamp, node_id)

    for node_id in range(node_count):
        log_file = f"shadow.data/hosts/node{node_id}/gossipsub.1000.stderr"

        if not os.path.exists(log_file):
            print(f"Warning: Log file not found: {log_file}")
            continue

        with open(log_file, 'r') as f:
            for line in f:
                # Match: [gossipsub-node-X] YYYY/MM/DD HH:MM:SS.microseconds main.go:206: Received message N:
                match = re.search(r'\[gossipsub-node-\d+\] (\d{4}/\d{2}/\d{2} \d{2}:\d{2}:\d{2}\.\d+) main\.go:\d+: Received message \d+:', line)
                if match:
                    timestamp_str = match.group(1)
                    timestamp = parse_timestamp(timestamp_str)
                    events.append((timestamp, node_id))

    # Sort events by timestamp
    events.sort(key=lambda x: x[0])

    # Calculate cumulative totals
    cumulative_data = []
    total_count = 0

    for timestamp, node_id in events:
        total_count += 1
        cumulative_data.append((timestamp, total_count))

    return cumulative_data


def extract_config_info() -> tuple:
    """Extract message size and TTE status from Shadow configuration."""
    config_file = "shadow-gossipsub.yaml"
    if not os.path.exists(config_file):
        return None, None

    try:
        with open(config_file, 'r') as f:
            config = yaml.safe_load(f)

        # Get first host's process args
        for host_name, host_config in config.get('hosts', {}).items():
            processes = host_config.get('processes', [])
            if processes:
                args = processes[0].get('args', '')
                # Parse -msg-size from args
                msg_size = None
                match = re.search(r'-msg-size\s+(\d+)', args)
                if match:
                    msg_size = int(match.group(1))

                # Check for -enable-tte flag
                enable_tte = '-enable-tte' in args

                return msg_size, enable_tte
    except Exception as e:
        print(f"Warning: Could not extract config info: {e}")

    return None, None


def plot_propagation(node_count: int, output_file: str = 'message_propagation.png', max_x: float = None):
    """Plot message propagation over time."""
    print(f"Parsing Shadow logs for {node_count} nodes...")

    cumulative_data = parse_shadow_logs(node_count)
    msg_size, enable_tte = extract_config_info()

    if not cumulative_data:
        print("Error: No message reception events found in logs")
        return

    # Calculate metric: total_received / node_count
    timestamps = [t for t, _ in cumulative_data]
    avg_per_node = [count / node_count for _, count in cumulative_data]

    # Make timestamps relative to publish time (2000/01/01 00:02:00 = 120 seconds)
    publish_time = 120.0
    timestamps = [(t - publish_time) * 1000 for t in timestamps]  # Convert to milliseconds

    # Create plot
    plt.figure(figsize=(10, 6))
    plt.plot(timestamps, avg_per_node, linewidth=2)
    plt.xlabel('Time (ms)', fontsize=12)
    plt.ylabel('Average messages received per node', fontsize=12)

    # Build title with message size and TTE status
    title = f'Message Propagation Over Time ({node_count} nodes'
    if msg_size is not None:
        title += f', {msg_size}B'
    if enable_tte is not None:
        title += f', TTE={"ON" if enable_tte else "OFF"}'
    title += ')'
    plt.title(title, fontsize=14)
    plt.grid(True, alpha=0.3)

    # Add horizontal line at expected final value (N messages per node for N nodes)
    plt.axhline(y=node_count, color='r', linestyle='--', alpha=0.5, label=f'Expected final: {node_count}')

    # Set x-axis limits: always start at 0, optionally set max
    if max_x is not None:
        plt.xlim(left=0, right=max_x)
    else:
        plt.xlim(left=0)

    plt.legend()
    plt.tight_layout()

    # Save plot
    plt.savefig(output_file, dpi=150)
    print(f"\nPlot saved to: {output_file}")

    # Print statistics
    if cumulative_data:
        start_time = timestamps[0]
        end_time = timestamps[-1]
        duration = end_time - start_time
        final_avg = avg_per_node[-1]

        print(f"\nPropagation Statistics:")
        if msg_size is not None:
            print(f"  Message size: {msg_size} bytes")
        if enable_tte is not None:
            print(f"  TopicTableExtension: {'Enabled' if enable_tte else 'Disabled'}")
        print(f"  Start time: {start_time:.3f}ms (relative to publish)")
        print(f"  End time: {end_time:.3f}ms (relative to publish)")
        print(f"  Duration: {duration:.3f}ms")
        print(f"  Final average: {final_avg:.2f} messages/node")
        print(f"  Expected: {node_count} messages/node")
        print(f"  Total events: {len(cumulative_data)}")


def main():
    parser = argparse.ArgumentParser(
        description='Plot message propagation over time from Shadow simulation logs',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  python3 plot_propagation.py 10
  python3 plot_propagation.py 20 -o propagation_20nodes.png
  python3 plot_propagation.py 10 --output results/test1.png
  python3 plot_propagation.py 10 --max-x 5000
        """
    )

    parser.add_argument('node_count', type=int,
                        help='Number of nodes in the simulation')
    parser.add_argument('-o', '--output', type=str,
                        default='message_propagation.png',
                        help='Output file path for the plot (default: message_propagation.png)')
    parser.add_argument('--max-x', type=float,
                        default=None,
                        help='Maximum x-axis value in milliseconds (default: auto)')

    args = parser.parse_args()

    if args.node_count <= 0:
        parser.error("node-count must be positive")

    if not os.path.exists("shadow.data"):
        print("Error: shadow.data directory not found. Run simulation first with 'make run-sim'")
        sys.exit(1)

    plot_propagation(args.node_count, args.output, args.max_x)


if __name__ == "__main__":
    main()
