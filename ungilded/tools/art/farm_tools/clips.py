"""Names, times in ms and the clips of sprite.tres that show them."""
MORE = dict(sow=('toss', [110, 60, 90, 170], ['sow']), water=('pour', [80, 90, 160, 160, 160], ['water']),
    **{f'pick_{k}': (f'pull_{k}', [90, 110, 80, 170], [f'pick_{k}']) for k in ('turnip', 'carrot', 'potato')}, scythe=('reap', [120, 40, 40, 190, 80], ['scythe']))
FISH = dict(fish_ready=('rod_ready', [400], ['fish_ready']), fish_cast=('rod_cast', [100, 40, 40, 80, 200], ['fish_cast']), fish_wait=('rod_wait', [260] * 4, ['fish_wait']),
    fish_reel=('rod_reel', [90] * 4, ['fish_reel']), fish_catch=('rod_catch', [90, 90, 1020], ['fish_catch']),
    fish_show=('rod_show', [90, 90, 1020], ['fish_show']))
