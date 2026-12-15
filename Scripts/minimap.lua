return function(G)
local M = {visible=false}
local key = {KeyName=FName("M")}
local held, world, pawnAddress, origin, ray, nextScan = false, nil, nil, nil, 96, 0
local cells, queue, cursor = {}, {}, 1
local doors, doorRefresh = {}, 0
local sweep
local system = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
local statics = StaticFindObject("/Script/Engine.Default__GameplayStatics")
local cyan = {R=0.05,G=0.85,B=1,A=0.85}
local clear = {R=0,G=0,B=0,A=0}
local function valid(o) return o and o:IsValid() end
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<1e9 end
local function remember(p)
    if not finite(p.X) or not finite(p.Y) or not finite(p.Z) then return end
    local x,y,z = math.floor(p.X/50),math.floor(p.Y/50),math.floor(p.Z/100)
    local id = x..":"..y..":"..z
    if cells[id] then return end
    if queue[cursor] then cells[queue[cursor]]=nil end
    queue[cursor], cells[id] = id, {x=x*50+25,y=y*50+25,z=z*100+50,gx=x,gy=y,gz=z}
    cursor = cursor%16384+1
end
function M.draw(hud,width,height,pc,gm)
    local down = pc:IsInputKeyDown(key)
    local pressed = down and not held
    held = down
    if not gm:IsGameForeground() or gm:IsGameMenuShown() or gm:GetIsDreameaterLoading() or
            pc._IsInCutscene or pc._IsInDialog or pc._IsInvestigatingObject or
            not valid(pc.Pawn) or not valid(pc.PlayerCameraManager) then return end
    local name, address = pc:GetWorld():GetFullName(), pc.Pawn:GetAddress()
    if world~=name or pawnAddress~=address then
        world,pawnAddress = name,address
        cells,queue,cursor,origin,ray,nextScan = {},{},1,nil,96,0
        doors,doorRefresh = {},0
        sweep=nil
    end
    if pressed then M.visible=not M.visible end
    if not M.visible then return end
    local camera = pc.PlayerCameraManager:GetCameraLocation()
    if not finite(camera.X) or not finite(camera.Y) or not finite(camera.Z) then return end
    local now = statics:GetRealTimeSeconds(pc)
    if now>=doorRefresh then
        doors=FindAllOf("DoorTriggerComponent") or {}
        doorRefresh=now+2
    end
    local moved = not origin or (camera.X-origin.X)^2+(camera.Y-origin.Y)^2>10000 or
        math.abs(camera.Z-60-origin.Z)>75
    if moved and ray>=96 then
        origin,ray = {X=camera.X,Y=camera.Y,Z=camera.Z-60},0
    end
    -- Sweep a volume across seams, then admit only floor-supported cells.
    -- Spread floor checks across frames instead of tracing a whole fan at once.
    if ray<96 and now>=nextScan then
        nextScan=now+0.05
        for _=1,16 do
            if ray>=96 then break end
            if not sweep then
                local angle=ray*math.pi*2/96
                local dx,dy=math.cos(angle),math.sin(angle)
                local finish={X=origin.X+dx*1500,Y=origin.Y+dy*1500,Z=origin.Z}
                local hit={}
                local blocked=system:SphereTraceSingle(pc.Pawn,origin,finish,30,0,true,{pc.Pawn},0,hit,true,clear,clear,0)
                -- Location is the swept sphere center, not the wall contact point.
                local endpoint=blocked and hit.Location or finish
                local distance=math.sqrt((endpoint.X-origin.X)^2+(endpoint.Y-origin.Y)^2)
                sweep={dx=dx,dy=dy,d=0,limit=distance}
                if blocked and hit.bStartPenetrating then sweep.limit=-1 end
            end
            if sweep.d>sweep.limit then
                sweep=nil
                ray=ray+1
            else
                local p={X=origin.X+sweep.dx*sweep.d,Y=origin.Y+sweep.dy*sweep.d,Z=origin.Z}
                local floorHit={}
                local supported=system:LineTraceSingle(pc.Pawn,p,{X=p.X,Y=p.Y,Z=p.Z-180},0,true,
                    {pc.Pawn},0,floorHit,true,clear,clear,0)
                -- Stop at the first void or steep surface; do not resume beyond it.
                if supported and floorHit.ImpactNormal.Z>=0.65 then
                    remember(p)
                    sweep.d=sweep.d+25
                else
                    sweep=nil
                    ray=ray+1
                end
            end
        end
    end
    local size=math.min(280,width*0.28,height*0.38)
    local left,top=width-size-24,24
    local cx,cy,scale=left+size/2,top+size/2,(size-16)/3000
    hud:DrawRect({R=0.005,G=0.025,B=0.04,A=0.8},left,top,size,size)
    hud:DrawLine(left,top,left+size,top,cyan,1)
    hud:DrawLine(left+size,top,left+size,top+size,cyan,1)
    hud:DrawLine(left+size,top+size,left,top+size,cyan,1)
    hud:DrawLine(left,top+size,left,top,cyan,1)
    local fill={R=0.08,G=0.36,B=0.38,A=0.75}
    local outline={R=0.65,G=0.95,B=1,A=0.95}
    for _,cell in pairs(cells) do
        if math.abs(cell.z-(camera.Z-60))<125 then
            local x,y=cx+(cell.x-camera.X)*scale,cy+(cell.y-camera.Y)*scale
            local s=math.max(2,50*scale)
            if x-s/2>left+4 and x+s/2<left+size-4 and y-s/2>top+4 and y+s/2<top+size-4 then
                hud:DrawRect(fill,x-s/2,y-s/2,s,s)
                local function absent(dx,dy)
                    return not cells[(cell.gx+dx)..":"..(cell.gy+dy)..":"..cell.gz]
                end
                if absent(-1,0) then hud:DrawLine(x-s/2,y-s/2,x-s/2,y+s/2,outline,1) end
                if absent(1,0) then hud:DrawLine(x+s/2,y-s/2,x+s/2,y+s/2,outline,1) end
                if absent(0,-1) then hud:DrawLine(x-s/2,y-s/2,x+s/2,y-s/2,outline,1) end
                if absent(0,1) then hud:DrawLine(x-s/2,y+s/2,x+s/2,y+s/2,outline,1) end
            end
        end
    end
    local shown={}
    for _,door in ipairs(doors) do
        if valid(door) then
            local owner=door:GetOwner()
            if valid(owner) and owner:GetWorld():GetFullName()==world then
                local level=owner:GetOuter()
                if valid(level) and level:IsA("/Script/Engine.Level") and level.bIsVisible then
                    local p=door:K2_GetComponentLocation()
                    local x,y=cx+(p.X-camera.X)*scale,cy+(p.Y-camera.Y)*scale
                    local id=math.floor(x/6)..":"..math.floor(y/6)
                    if math.abs(p.Z-camera.Z)<180 and x>left+8 and x<left+size-8 and
                            y>top+8 and y<top+size-8 and not shown[id] then
                        shown[id]=true
                        local color=door._Locked and {R=1,G=0.2,B=0.25,A=1} or {R=0.25,G=1,B=0.55,A=1}
                        hud:DrawRect({R=0,G=0.03,B=0.04,A=1},x-5,y-4,10,8)
                        hud:DrawLine(x-4,y-3,x+4,y-3,color,2)
                        hud:DrawLine(x-4,y+3,x+4,y+3,color,2)
                        hud:DrawLine(x-4,y-3,x-4,y+3,color,2)
                        hud:DrawLine(x+4,y-3,x+4,y+3,color,2)
                    end
                end
            end
        end
    end
    local yaw=math.rad(pc.PlayerCameraManager:GetCameraRotation().Yaw)
    local dx,dy=math.cos(yaw),math.sin(yaw)
    local white={R=0.8,G=1,B=1,A=1}
    hud:DrawLine(cx+dx*8,cy+dy*8,cx-dx*5-dy*5,cy-dy*5+dx*5,white,2)
    hud:DrawLine(cx+dx*8,cy+dy*8,cx-dx*5+dy*5,cy-dy*5-dx*5,white,2)
    hud:DrawLine(cx-dx*5-dy*5,cy-dy*5+dx*5,cx-dx*5+dy*5,cy-dy*5-dx*5,white,2)
end
return M
end
