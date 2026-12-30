using System.Linq;
using PF2e.Equipment;
using Ungilded.Freeplay;

namespace Ungilded.Combat;

/// <summary>What a hero's sprite shows of the weapon the rules give it.</summary>
public partial class UnitVisual3D
{
    private ItemInstance? _mainWeapon;

    /// <summary>See <see cref="BillboardSpriteAnimator.StandAway"/>.</summary>
    public void StandAway()
    {
        if (_isHero) _sprite.StandAway();
    }

    /// <summary>See <see cref="BillboardSpriteAnimator.DrawWeapons"/>.</summary>
    public void DrawWeapons() => _sprite.DrawWeapons();

    /// <summary>See <see cref="BillboardSpriteAnimator.SheatheWeapons"/>.</summary>
    public void SheatheWeapons()
    {
        if (_isHero) _sprite.SheatheWeapons();
    }

    /// <summary>A hero who began the fight without a weapon keeps the usual picture. A held light is no weapon here.</summary>
    private void RefreshArms()
    {
        if (!_isHero || _character.Equipment is not { } gear) return;
        if (_character.Id == OwnHero.Id) OwnHeroHands.Show(gear);
        bool offHand = gear.IsShieldInHand || gear.OffHandWeapon is { Light: null };
        _sprite.OffHandEmpty = !offHand;
        if (gear.MainHandWeapon is { Light: null } weapon)
        {
            _mainWeapon = weapon;
            _sprite.ArmsLeft = ArmsLeft.Armed;
        }
        else if (_mainWeapon != null)
            _sprite.ArmsLeft = offHand ? ArmsLeft.MainLost
                : gear.CarriedItems.Contains(_mainWeapon) ? ArmsLeft.MainAway : ArmsLeft.Bare;
    }
}
