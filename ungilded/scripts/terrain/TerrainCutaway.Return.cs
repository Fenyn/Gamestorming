using Godot;

namespace Ungilded.Terrain;

public partial class TerrainCutaway
{
    /// <summary>Write this cut into the shader globals again, after another stage in the same world has used them.</summary>
    public void TakeBack()
    {
        if (_map == null) return;
        RenderingServer.GlobalShaderParameterSet(MapGlobal, _texture!);
        WriteRect();
        if (_openRoom)
        {
            RenderingServer.GlobalShaderParameterSet(ShowGlobal, _showTexture!);
            RenderingServer.GlobalShaderParameterSet(TilesGlobal, _tilesTexture!);
        }
        if (_holesTexture != null) RenderingServer.GlobalShaderParameterSet(HolesGlobal, _holesTexture);
        WriteState(State);
    }
}
