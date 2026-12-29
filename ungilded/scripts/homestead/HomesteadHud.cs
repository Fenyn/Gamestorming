using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The clock with the gold, the toolbar, the backpack page on the menu key, and the page of offers.</summary>
public partial class HomesteadHud : Control
{
    [Export] public ItemIconCatalog Icons { get; set; } = null!;

    public FarmToolbar Toolbar { get; private set; } = null!;
    public BackpackPage Page { get; private set; } = null!;

    public OfferPage Offers { get; private set; } = null!;
    public HomesteadOffers Books { get; private set; } = null!;

    /// <summary>What is being put on the farm, and the key that starts it.</summary>
    public PlacingBar Placing { get; private set; } = null!;
    public KeyButton BuildKey { get; private set; } = null!;

    private ClockPanel _clock = null!;
    private PackView _view = null!;

    public override void _Ready()
    {
        _clock = GetNode<ClockPanel>("%Clock");
        Toolbar = GetNode<FarmToolbar>("%Toolbar");
        Page = GetNode<BackpackPage>("%Backpack");
        Offers = GetNode<OfferPage>("%Offers");
        Placing = GetNode<PlacingBar>("%Placing");
        BuildKey = GetNode<KeyButton>("%BuildKey");
        AddToGroup(PauseMenu.HostGroup);
    }

    /// <summary>The bar with the price stands where the toolbar was while the player puts things on the farm.</summary>
    public void SetPlacing(bool placing)
    {
        (Placing.Visible, Toolbar.Visible) = (placing, !placing);
        GetNode<Control>("%BuildPlate").Visible = !placing;
    }

    /// <param name="itemName">The name of an item that is no tool.</param>
    public void Open(HomesteadState state, System.Func<string, string> itemName)
    {
        _view = new(state, Icons, itemName);
        Page.Set(state.Pack, _view);
        Books = new(state, Icons, itemName);
        Page.Changed += () => Show(state);
        Offers.Changed += () => Show(state);
    }

    public void Show(HomesteadState state)
    {
        _clock.Show(state.Clock, state.Gold);
        Toolbar.Show(state.Pack, _view);
    }
}
