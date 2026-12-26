"""Forest rooms."""
from dress import dress, many, p
from marks import edges, off, scatter

dress("pond_clearing",
      # The fisher's stage, half on the bank and half over the water.
      p("r/life_stage", 10.3, 5.05, 0, 0.98, 0.05), p("w/bucket", 12.4, 4.4, 30, find="bucket"), p("catch", 12.7, 4.0, 40, find="bucket", after=True), p("w/rope_coil", 8.4, 4.4, 60),
      many("r/life_eel_trap", [(6.7, 3.7, 20), (7.4, 3.3, 200, 0.9)]), p("w/basket_b", 6.0, 3.3), p("t/dagger", 7.3, 4.0, 30),
      p("r/life_eel_trap", 7.5, 5.6, 100, 1.0, -0.12, find="trap"), p("r/life_eel_trap", 7.2, 4.4, 60, find="trap", after=True), p("w/rope_coil", 7.15, 4.9, 0, 0.8, find="trap"),
      p("r/life_log_old", 16.0, 2.45, 0, 0.92), p("scorch", 16.0, 3.7, 0, 1.0, 0.012), p("ash", 16.0, 3.7, 0, 0.9, 0.014), many("r/rock", [(15.5, 3.5, 0, 0.7), (15.7, 4.1, 70, 0.7), (16.4, 4.0, 140, 0.7), (16.5, 3.4, 200, 0.7)]), p("w/pan", 14.9, 3.4, 30), p("r/life_fern_b", 17.6, 2.3),
      p("r/life_lily_a", 11.6, 9.6, 20, 1, 0.01), p("r/life_lily_b", 8.6, 10.4, 80, 1, 0.012), p("r/life_lily_b", 12.0, 7.4, 200, 1, 0.012),
      many("r/life_iris_a", [(6.1, 10.7), (13.4, 11.7, 60), (6.4, 6.6, 120)]), many("r/life_iris_b", [(6.4, 11.1, 40), (13.8, 6.4, 90)]), many("r/life_rush_a", [(13.6, 5.5), (6.3, 7.4, 60), (12.9, 12.2, 200)]), many("r/life_rush_b", [(13.2, 5.2), (5.9, 11.6)]),
      many("r/life_reed_b", [(13.9, 5.0), (6.6, 5.9, 90)]), p("r/life_fern_a", 4.6, 12.6), p("r/life_fern_c", 3.3, 3.4), p("w/mud_track", 12.0, 3.1, 170, (1.0, 1, 0.7), 0.012), scatter("pond_clearing", ["r/flowers_mixed", "r/flowers_red", "r/mushroom"], 10),
      lamps=[], finds=dict(look=(6.8, 3.6), log=(16.0, 2.6), trap=(7.4, 5.5), bucket=(12.4, 4.4)))
