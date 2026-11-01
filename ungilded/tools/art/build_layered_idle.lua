-- Save and reopen a five-frame idle from named RGBA layers and a locked palette.
local dir = assert(app.params.dir, 'dir required')
local character = assert(app.params.character, 'character required')
local width, height = tonumber(app.params.width or '64'), tonumber(app.params.height or '72')
local file = assert(io.open(dir .. 'layers.json','r'))
local names = json.decode(file:read('*a'))
file:close()
local s = Sprite(width,height,ColorMode.RGB)
for frame=2,5 do s:newEmptyFrame() end
local colours = {}
for hex in io.lines(dir .. 'palette.txt') do
  if #hex == 6 then colours[#colours+1]=hex end
end
local palette = Palette(#colours+1)
palette:setColor(0,Color{r=0,g=0,b=0,a=0})
for i,h in ipairs(colours) do
  palette:setColor(i,Color{r=tonumber(h:sub(1,2),16),g=tonumber(h:sub(3,4),16),b=tonumber(h:sub(5,6),16),a=255})
end
s:setPalette(palette)
local placeholder=s.layers[1]
for _,name in ipairs(names) do
  local layer=s:newLayer()
  layer.name=name
  for frame=1,5 do
    s:newCel(layer,frame,Image{fromFile=dir .. 'layers/frame_' .. frame .. '/' .. name .. '.png'},Point(0,0))
  end
end
s:deleteLayer(placeholder)
s:newTag(1,5).name='Rest'
local durations={0.500,0.375,0.125,0.375,0.625}
for frame=1,5 do s.frames[frame].duration=durations[frame] end
local path=dir .. character .. '.aseprite'
s:saveAs(path)
s:close()
local re=Sprite{fromFile=path}
assert(re.width==width and re.height==height and #re.layers==#names and #re.frames==5)
for i,name in ipairs(names) do assert(re.layers[i].name==name) end
local log=assert(io.open(dir .. 'master_check.log','w'))
for frame=1,5 do
  assert(math.abs(re.frames[frame].duration-durations[frame])<0.001)
  local got=Image(width,height,ColorMode.RGB)
  got:drawSprite(re,frame)
  local expected=Image{fromFile=dir .. 'rest_' .. frame .. '.png'}
  local diff=0
  for y=0,height-1 do for x=0,width-1 do
    local a,b=got:getPixel(x,y),expected:getPixel(x,y)
    if a~=b and not(app.pixelColor.rgbaA(a)==0 and app.pixelColor.rgbaA(b)==0) then diff=diff+1 end
  end end
  log:write('frame ' .. frame .. ': ' .. diff .. ' different pixels\n')
  assert(diff==0)
end
log:write(#re.layers .. ' layers, 5 frames, reopen composite PASS\n')
log:close()
re:close()
