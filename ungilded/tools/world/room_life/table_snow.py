"""Snow rooms."""
from dress import dress, many, p
from marks import scatter

dress("frozen_lake",
      p("roof_ice", 11.0, 9.5, 6, 0.86), many("ice_crack_0", [(10.2, 11.3, 0, 1.4, 0.014), (13.6, 8.6, 120, 1.3, 0.014)]), many("ice_crack_1", [(8.2, 8.4, 40, 1.4, 0.014), (12.0, 7.0, 200, 1.2, 0.015)]),
      # Two holes, two fishers.
      p("ice_hole", 6.4, 6.4, 0, 1.0, 0.013), p("w/loft_stool", 6.4, 5.5, 10, 1.1), p("w/bucket", 5.6, 6.0, find="bucket"), p("catch", 5.6, 6.1, 20, find="bucket", after=True), p("w/blanket_folded", 7.2, 5.6, 30),
      p("ice_hole", 15.3, 11.3, 70, 1.05, 0.013), p("w/loft_stool", 16.3, 11.2, 40, 1.1), p("w/rope_coil", 15.0, 11.9, 0, 0.9, find="line"), p("catch", 14.3, 11.6, 60, find="line", after=True), p("w/hand_lantern", 16.2, 11.9, 0, 1.3),
      p("sled", 13.2, 12.4, 12), p("catch", 13.1, 12.4, 10, 1.2, 0.235), p("w/sack_b", 12.6, 12.3, 0, 0.9, 0.23, find="sled"), p("w/rope_coil", 13.6, 12.5, 20, 0.7, 0.23),
      scatter("frozen_lake", ["r/rooms_drift_a", "r/rooms_drift_b", "r/rooms_drift_c"], 14, "i", y=0.004),
      lamps=[(16.2, 11.7, 1.0, (1.0, 0.66, 0.32), 1.6, 4.5), (11.0, 10.6, 1.2, (0.6, 0.85, 1.0), 0.9, 4.0)],
      finds=dict(look=(11.0, 9.6), sled=(12.9, 12.4), line=(15.6, 11.8), bucket=(5.7, 6.0)))
