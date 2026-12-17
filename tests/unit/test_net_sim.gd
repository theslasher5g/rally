extends GutTest

func test_disabled_delivers_immediately() -> void:
	var sim := NetSim.new(1)
	sim.send("a", 0.0)
	assert_eq(sim.poll(0.0), ["a"])


func test_latency_delays_packets() -> void:
	var sim := NetSim.new(1)
	sim.enabled = true
	sim.latency_ms = 100.0
	sim.send("a", 0.0)
	assert_eq(sim.poll(0.05).size(), 0)
	assert_eq(sim.poll(0.11), ["a"])


func test_full_loss_drops_everything() -> void:
	var sim := NetSim.new(1)
	sim.enabled = true
	sim.loss_percent = 100.0
	for i in 20:
		sim.send(i, 0.0)
	assert_eq(sim.pending_count(), 0)


func test_partial_loss_is_seeded_and_reproducible() -> void:
	var counts: Array[int] = []
	for run in 2:
		var sim := NetSim.new(7)
		sim.enabled = true
		sim.loss_percent = 30.0
		for i in 200:
			sim.send(i, 0.0)
		counts.append(sim.pending_count())
	assert_eq(counts[0], counts[1])
	assert_between(counts[0], 100, 180)
