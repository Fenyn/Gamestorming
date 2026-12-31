using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The clock with the gold, the toolbar, the backpack page on the menu key, the page of offers, and the storage.</summary>
public partial class HomesteadHud : Control
{
    [Export] public ItemIconCatalog Icons { get; set; } = null!;

    [Export] public ItemIconCatalog GearIcons { get; set; } = null!;

    public FarmToolbar Toolbar { get; private set; } = null!;
    public EnergyMeter Energy { get; private set; } = null!;
    public BackpackPage Page { get; private set; } = null!;

    public OfferPage Offers { get; private set; } = null!;
    public StoragePage Storage { get; private set; } = null!;
    public HomesteadOffers Books { get; private set; } = null!;

    /// <summary>What is being put on the farm, and the key that starts it.</summary>
    public PlacingBar Placing { get; private set; } = null!;
    public KeyButton BuildKey { get; private set; } = null!;
    public KeyButton MapKey { get; private set; } = null!;

    private ClockPanel _clock = null!;
    private PackView _view = null!;

    public override void _Ready()
    {
        _clock = GetNode<ClockPanel>("%Clock");
        Toolbar = GetNode<FarmToolbar>("%Toolbar");
        Energy = GetNode<EnergyMeter>("%Energy");
        Page = GetNode<BackpackPage>("%Backpack");
        Offers = GetNode<OfferPage>("%Offers");
        Storage = GetNode<StoragePage>("%Storage");
        Placing = GetNode<PlacingBar>("%Placing");
        BuildKey = GetNode<KeyButton>("%BuildKey");
        MapKey = GetNode<KeyButton>("%MapKey");
        AddToGroup(PauseMenu.HostGroup);
        Settings.KeyBindings.Watch(this, AlignKeys);
    }

    /// <summary>The key caps under the clock are as wide as the widest, so the words beside them start on one line.</summary>
    private void AlignKeys()
    {
        var caps = new[] { MapKey, BuildKey }.Select(key => key.GetNode<Control>("Cap")).ToArray();
        foreach (var cap in caps) cap.CustomMinimumSize = Vector2.Zero;
        float widest = caps.Max(cap => cap.GetCombinedMinimumSize().X);
        foreach (var cap in caps)
        {
            cap.CustomMinimumSize = new Vector2(widest, 0f);
            cap.GetNode<Label>("%Key").HorizontalAlignment = HorizontalAlignment.Center;
        }
    }

    /// <summary>The bar with the price stands where the toolbar was while the player puts things on the farm.</summary>
    public void SetPlacing(bool placing)
    {
        (Placing.Visible, Toolbar.Visible, Energy.Visible) = (placing, !placing, !placing);
        GetNode<Control>("%Keys").Visible = !placing;
    }

    /// <param name="itemName">The name of an item that is no tool.</param>
    public void Open(HomesteadState state, System.Func<string, string> itemName)
    {
        _view = new(state, Icons, itemName);
        Page.Set(state.Pack, _view);
        Books = new(state, Icons, GearIcons, itemName);
        Storage.Changed += () => Show(state);
        Page.Changed += () => Show(state);
        Page.Eat = state.Eat;
        Offers.Changed += () => Show(state);
    }

    public void Show(HomesteadState state)
    {
        _clock.Show(state.Clock, state.Gold);
        Toolbar.Show(state.Pack, _view);
        Energy.Show(state);
    }
}
