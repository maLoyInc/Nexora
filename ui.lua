-- NexoraHub presentation adapter. Feature callbacks stay owned by Main.lua.
local UI = {}
-- Urutan kelompok untuk section yang memakai Group="...".
-- info = penjelasan, setup = persiapan, tune = pengaturan, run = tombol jalan + status,
-- advanced = opsi lanjutan, recover = tombol pemulihan saat macet.
local groupRank={info=1,setup=2,tune=3,run=4,advanced=5,recover=6}
local groupName={setup="Persiapan",tune="Pengaturan",run="Jalankan",advanced="Lanjutan",recover="Jika Macet"}
local groupNumbered={setup=true,tune=true,run=true}
-- Dipakai section lama (tanpa Group): perilaku urutan lama dipertahankan.
local arrangeRows=(function()
return function(records)
    local rows=table.clone(records)
    table.sort(rows,function(a,b)
        if a.row.LayoutOrder==b.row.LayoutOrder then return a.serial<b.serial end
        return a.row.LayoutOrder<b.row.LayoutOrder
    end)
    local toggles={}
    local function normalized(title) return title:lower():gsub('[^%w]','') end
    for _,entry in rows do if entry.kind=='toggle' then table.insert(toggles,entry) end end
    for _,entry in records do
        if entry.title:match('^Status') or entry.title:match('Status$') then
            local needle=normalized(entry.title:gsub('^Status%s*',''):gsub('%s*Status$',''))
            local target
            if needle~='' then for _,toggle in toggles do
                if normalized(toggle.title):find(needle,1,true) then target=toggle;break end
            end end
            target=target or toggles[#toggles]
            if target then
                local i=table.find(rows,entry)
                if i then table.remove(rows,i) end
                table.insert(rows,table.find(rows,target)+1,entry)
            end
        end
    end
    local first
    for _,entry in rows do if entry.kind=='toggle' then first=entry;break end end
    if not first then return rows end
    local filters,sliders,rest={},{},{}
    for _,entry in rows do
        if entry.kind=='filter' then table.insert(filters,entry)
        elseif entry.kind=='slider' then table.insert(sliders,entry)
        else table.insert(rest,entry) end
    end
    local position=table.find(rest,first)
    for _,entry in filters do table.insert(rest,position,entry);position+=1 end
    for _,entry in sliders do table.insert(rest,position,entry);position+=1 end
    return rest
end

end)()
-- Dipakai section baru (ada Group): urut menurut kelompok, lalu urutan pembuatan.
-- Hasil: daftar {record=...} dan {caption=kelompok, number=n} (judul langkah).
local function arrangeGrouped(records)
    local rows=table.clone(records)
    for _,entry in rows do
        entry.slot=groupRank[entry.group] and entry.group or "tune"
    end
    -- Di grup "run": toggle utama dulu, baru status/tombol lain.
    local function sub(entry) return entry.slot=="run" and entry.kind~="toggle" and 1 or 0 end
    table.sort(rows,function(a,b)
        local ra,rb=groupRank[a.slot],groupRank[b.slot]
        if ra~=rb then return ra<rb end
        local sa,sb=sub(a),sub(b)
        if sa~=sb then return sa<sb end
        return a.serial<b.serial
    end)
    local seen,distinct={},0
    for _,entry in rows do
        if entry.row.Visible and groupName[entry.slot] and not seen[entry.slot] then
            seen[entry.slot]=true;distinct+=1
        end
    end
    local result,number,last={},0,nil
    for _,entry in rows do
        if distinct>=2 and entry.row.Visible and entry.slot~=last then
            last=entry.slot
            if groupName[entry.slot] then
                if groupNumbered[entry.slot] then number+=1 end
                table.insert(result,{caption=entry.slot,number=groupNumbered[entry.slot] and number or nil})
            end
        end
        table.insert(result,{record=entry})
    end
    return result
end
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local function measure(label,value,size,width)
    local ok,result=pcall(function()
        local p=Instance.new("GetTextBoundsParams")
        p.Text=value;p.Font=label.FontFace;p.Size=size;p.Width=width
        return TextService:GetTextBoundsAsync(p)
    end)
    if ok and result then return result end
    return TextService:GetTextSize(value,size,Enum.Font.GothamBold,Vector2.new(width,10000))
end
local theme = {
    Main = Color3.fromRGB(5,5,5), Card = Color3.fromRGB(14,14,14),
    Line = Color3.fromRGB(48,48,48), Text = Color3.fromRGB(255,255,255),
    Muted = Color3.fromRGB(215,215,215), Red = Color3.fromRGB(255,255,255),
    Selected = Color3.fromRGB(38,38,38), Green = Color3.fromRGB(255,255,255)
}
local tabNames = {"PNB","Posisi","Penjaga","Auto Farm","Auto Rotation",
    "Visual Spoof","Grow Scan","World","Config","AFK & Return"}
local tabOrder = {}
for i,name in ipairs(tabNames) do tabOrder[name] = i end
local atlasData = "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"
local logoData = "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"
local function decode(data)
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local map = {}
    for i=1,#alphabet do map[alphabet:sub(i,i)] = i-1 end
    local bytes,acc,bits = {},0,0
    for i=1,#data do
        local value = map[data:sub(i,i)]
        if value then
            acc = acc*64+value
            bits += 6
            if bits >= 8 then
                bits -= 8
                bytes[#bytes+1] = string.char(math.floor(acc/2^bits)%256)
                acc %= 2^bits
            end
        end
    end
    return table.concat(bytes)
end
local images
local function assets()
    if images then return images end
    images = {}
    local asset = getcustomasset or getsynasset
    if type(asset) ~= "function" or type(writefile) ~= "function" then
        warn("[NexoraUI] Custom image API unavailable; using built-in fallback icons")
        return images
    end
    for name,data in pairs({Logo=logoData,Atlas=atlasData}) do
        local ok,result = pcall(function()
            local path = "nexora-ui-mono1-"..name..".png"
            if type(isfile) ~= "function" or not isfile(path) then
                writefile(path,decode(data))
            end
            return asset(path)
        end)
        if ok then images[name]=result else warn("[NexoraUI] Image:",result) end
    end
    return images
end
--[=[
ISC License

Copyright (c) 2026 Lucide Icons and Contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

---

The following Lucide icons are derived from the Feather project:

airplay, alert-circle, alert-octagon, alert-triangle, aperture, arrow-down-circle, arrow-down-left, arrow-down-right, arrow-down, arrow-left-circle, arrow-left, arrow-right-circle, arrow-right, arrow-up-circle, arrow-up-left, arrow-up-right, arrow-up, at-sign, calendar, cast, check, chevron-down, chevron-left, chevron-right, chevron-up, chevrons-down, chevrons-left, chevrons-right, chevrons-up, circle, clipboard, clock, code, columns, command, compass, corner-down-left, corner-down-right, corner-left-down, corner-left-up, corner-right-down, corner-right-up, corner-up-left, corner-up-right, crosshair, database, divide-circle, divide-square, dollar-sign, download, external-link, feather, frown, hash, headphones, help-circle, info, italic, key, layout, life-buoy, link-2, link, loader, lock, log-in, log-out, maximize, meh, minimize, minimize-2, minus-circle, minus-square, minus, monitor, moon, more-horizontal, more-vertical, move, music, navigation-2, navigation, octagon, pause-circle, percent, plus-circle, plus-square, plus, power, radio, rss, search, server, share, shopping-bag, sidebar, smartphone, smile, square, table-2, tablet, target, terminal, trash-2, trash, triangle, tv, type, upload, x-circle, x-octagon, x-square, x, zoom-in, zoom-out

The MIT License (MIT) (for the icons listed above)

Copyright (c) 2013-present Cole Bemis

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

]=]
local premiumIconMap={["Profil"]=1,["PNB"]=2,["Posisi"]=3,["Penjaga"]=4,["Auto Farm"]=5,["Auto Rotation Premium"]=6,["Visual Spoof"]=7,["Grow Scan"]=8,["Shop"]=9,["World"]=10,["Config"]=11,["AFK & Return"]=12,["Role"]=13,["Event"]=14,["Vending"]=15,["Settings"]=16,["Auto Rotation"]=6,["Position"]=3,["Profile"]=1,["World to World"]=10,["Status"]=8,["Auto Chat"]=16}
local premiumTabImage
local function premiumAtlas()
 if premiumTabImage then return premiumTabImage end
 local asset=getcustomasset or getsynasset
 if type(asset)~="function" or type(writefile)~="function" then return nil end
 local ok,result=pcall(function()
 local path="nexora-tabs-orange1.png"
 if type(isfile)~="function" or not isfile(path) then writefile(path,decode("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")) end
 return asset(path)
 end)
 if ok then premiumTabImage=result end
 return premiumTabImage
end

local function new(class,props,parent)
    local obj = Instance.new(class)
    for key,value in pairs(props or {}) do obj[key]=value end
    obj.Parent=parent
    return obj
end
local function corner(obj,radius)
    new("UICorner",{CornerRadius=UDim.new(0,radius or 8)},obj)
end
local function outline(obj)
    return new("UIStroke",{Color=theme.Line,Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},obj)
end
local function text(parent,value,size,props)
    local defaults = {BackgroundTransparency=1,Text=tostring(value or ""),
        TextColor3=theme.Text,TextSize=size or 14,FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,
        BorderSizePixel=0,Size=UDim2.fromScale(1,1)}
    for key,val in pairs(props or {}) do defaults[key]=val end
    return new("TextLabel",defaults,parent)
end
local function button(parent,value,props)
    local defaults = {Text=tostring(value or ""),TextColor3=theme.Text,
        TextSize=14,FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),BackgroundColor3=theme.Card,
        BorderSizePixel=0,AutoButtonColor=true}
    for key,val in pairs(props or {}) do defaults[key]=val end
    return new("TextButton",defaults,parent)
end
local function list(parent,gap)
    return new("UIListLayout",{Padding=UDim.new(0,gap or 8),
        SortOrder=Enum.SortOrder.LayoutOrder},parent)
end
local function padding(parent,amount)
    new("UIPadding",{PaddingTop=UDim.new(0,amount),PaddingBottom=UDim.new(0,amount),
        PaddingLeft=UDim.new(0,amount),PaddingRight=UDim.new(0,amount)},parent)
end
local function callback(options,...)
    if type(options.Callback)=="function" then
        local ok,err = pcall(options.Callback,...)
        if not ok then warn("[NexoraUI] "..tostring(options.Title)..":",err) end
    end
end
local function logo(parent,size)
    local holder=new("Frame",{BackgroundTransparency=1,Size=UDim2.fromOffset(size,size)},parent)
    if assets().Logo then
        new("ImageLabel",{BackgroundTransparency=1,Image=images.Logo,
            Size=UDim2.fromScale(1,1),ScaleType=Enum.ScaleType.Fit},holder)
    else
        text(holder,"</>",size*0.6,{TextColor3=theme.Red,FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),
            TextXAlignment=Enum.TextXAlignment.Center})
    end
    return holder
end

function UI:CreateWindow(options)
    options=options or {}
    local player=Players.LocalPlayer
    local parent=player:WaitForChild("PlayerGui")
    pcall(function() parent=game:GetService("CoreGui") end)
    local gui=new("ScreenGui",{Name="NexoraHubCustomUI",ResetOnSpawn=false,
        IgnoreGuiInset=false,ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=90})
    local mounted=pcall(function() gui.Parent=parent end)
    if not mounted then gui.Parent=player:WaitForChild("PlayerGui") end
    local connections={}
    local function connect(signal,fn)
        local connection=signal:Connect(fn)
        connections[#connections+1]=connection
        return connection
    end
    local window={UIElements={},Tabs={},Gui=gui,StyleVersion="20261218-guided-layout-1"}
    local rowRecords={}
    local serialCounter=0
    local arrangePending=false
    local delayToken=0
    local captionStore=setmetatable({},{__mode="k"})
    -- Judul langkah ("1 Persiapan", "2 Pengaturan", ...) di dalam body section.
    local function captionFor(parent,key)
        local store=captionStore[parent]
        if not store then store={};captionStore[parent]=store end
        local caption=store[key]
        if caption and caption.frame.Parent then return caption end
        local numbered=groupNumbered[key]==true
        local frame=new("Frame",{Name="GroupCaption_"..key,BackgroundTransparency=1,
            Size=UDim2.new(1,0,0,28)},parent)
        local badge=new("Frame",{Name="StepBadge",AnchorPoint=Vector2.new(0,0.5),
            Position=UDim2.new(0,8,0.5,0),Size=UDim2.fromOffset(18,18),BackgroundColor3=theme.Text,
            BorderSizePixel=0,Visible=numbered},frame)
        corner(badge,9)
        local number=text(badge,"",11,{TextColor3=Color3.new(0,0,0),TextXAlignment=Enum.TextXAlignment.Center})
        text(frame,groupName[key],12,{Name="StepTitle",Position=UDim2.fromOffset(numbered and 34 or 10,0),
            Size=UDim2.new(1,-(numbered and 40 or 16),1,0),TextColor3=numbered and theme.Text or theme.Muted})
        caption={frame=frame,number=number,badge=badge}
        store[key]=caption
        return caption
    end
    function window:ArrangeControls()
        local groups={}
        for i=#rowRecords,1,-1 do
            local record=rowRecords[i]
            local parent=record.row.Parent
            if not parent then table.remove(rowRecords,i)
            else
                groups[parent]=groups[parent] or {}
                table.insert(groups[parent],record)
            end
        end
        for parent,records in pairs(groups) do
            local grouped=false
            for _,record in records do if record.group then grouped=true;break end end
            if not grouped then
                for i,record in ipairs(arrangeRows(records)) do
                    if record.row.LayoutOrder~=i then record.row.LayoutOrder=i end
                end
            else
                local used={}
                for i,entry in ipairs(arrangeGrouped(records)) do
                    if entry.record then
                        if entry.record.row.LayoutOrder~=i then entry.record.row.LayoutOrder=i end
                    else
                        local caption=captionFor(parent,entry.caption)
                        used[entry.caption]=true
                        caption.frame.LayoutOrder=i;caption.frame.Visible=true
                        if entry.number then caption.number.Text=tostring(entry.number) end
                    end
                end
                local store=captionStore[parent]
                if store then for key,caption in pairs(store) do
                    if not used[key] and caption.frame.Parent then caption.frame.Visible=false end
                end end
            end
        end
    end
    function window:RequestArrange()
        delayToken+=1
        local token=delayToken
        -- Susun ulang sekali lagi sebentar kemudian: kode lain bisa mengubah urutan baris setelahnya.
        task.delay(0.75,function()
            if token==delayToken and gui.Parent then self:ArrangeControls() end
        end)
        if arrangePending then return end
        arrangePending=true
        task.defer(function()
            arrangePending=false
            if gui.Parent then self:ArrangeControls() end
        end)
    end
    local bounds=new("Frame",{Name="ViewportBounds",BackgroundTransparency=1,
        Size=UDim2.fromScale(1,1)},gui)
    local main=new("Frame",{Name="Main",Size=UDim2.fromOffset(600,390),
        AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),
        BackgroundColor3=theme.Main,BorderSizePixel=0,ClipsDescendants=true},bounds)
    corner(main,16)
    local glow=outline(main);glow.Color=Color3.fromRGB(70,70,70);glow.Thickness=1
    window.UIElements.Main=main
    local header=new("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,58)},main)
    local mark=logo(header,34); mark.Position=UDim2.fromOffset(18,12)
    local heading=text(header,options.Title or "NexoraHub",22,{Position=UDim2.fromOffset(64,0),
        Size=UDim2.fromOffset(148,58),FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold)})
    local env=type(getgenv)=="function" and getgenv() or _G
    local version=text(header,env.NexoraHubDisplayVersion or "",12,{
        Position=UDim2.fromOffset(190,17),Size=UDim2.fromOffset(62,24),
        BackgroundTransparency=1,TextColor3=Color3.fromRGB(215,215,215),
        FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),TextXAlignment=Enum.TextXAlignment.Left})
    local function alignVersion()
        local width=measure(heading,heading.Text,heading.TextSize,500).X
        version.Position=UDim2.fromOffset(heading.Position.X.Offset+width+8,17)
    end
    connect(heading:GetPropertyChangedSignal("Text"),alignVersion)
    connect(heading:GetPropertyChangedSignal("TextSize"),alignVersion)
    alignVersion()
    if options.Premium==true then
        local badge=new("Frame",{Name="PremiumBadge",BackgroundColor3=theme.Text,BorderSizePixel=0,
            Position=UDim2.new(1,-300,0,17),Size=UDim2.fromOffset(72,24)},header)
        corner(badge,12)
        text(badge,"PREMIUM",10,{Size=UDim2.fromScale(1,1),TextColor3=Color3.new(0,0,0),
            TextXAlignment=Enum.TextXAlignment.Center})
    end
    local function chromeButton(symbol,x,size)
        local b=button(header,symbol,{BackgroundColor3=Color3.fromRGB(24,24,24),
            Position=UDim2.new(1,x,0,14),Size=UDim2.fromOffset(30,30),TextSize=size})
        corner(b,8)
        return b
    end
    local minimize=chromeButton("−",-112,18)
    local maximize=chromeButton("□",-76,15)
    local close=chromeButton("×",-40,20)
    -- Language switch (ID | EN). Loader sets window.LanguageHandler.
    local langFrame=new("Frame",{Name="LanguageSwitch",BackgroundColor3=Color3.fromRGB(24,24,24),
        BorderSizePixel=0,Position=UDim2.new(1,-196,0,14),Size=UDim2.fromOffset(72,30)},header)
    corner(langFrame,8)
    local langButtons={}
    for i,code in ipairs({"id","en"}) do
        local b=button(langFrame,string.upper(code),{Name="Lang_"..code,
            Position=UDim2.fromOffset(3+(i-1)*33,3),Size=UDim2.fromOffset(33,24),
            BackgroundColor3=theme.Text,BackgroundTransparency=1,AutoButtonColor=false,TextSize=12})
        corner(b,6)
        langButtons[code]=b
    end
    function window:SetLanguageIndicator(code)
        code=code=="en" and "en" or "id"
        self.Language=code
        for key,b in pairs(langButtons) do
            local on=key==code
            b.BackgroundTransparency=on and 0 or 1
            b.TextColor3=on and Color3.new(0,0,0) or theme.Muted
        end
    end
    for code,b in pairs(langButtons) do
        connect(b.Activated,function()
            window:SetLanguageIndicator(code)
            if window.LanguageHandler then
                local ok,err=pcall(window.LanguageHandler,code)
                if not ok then warn("[NexoraUI] Language:",err) end
            end
        end)
    end
    window:SetLanguageIndicator("id")
    new("Frame",{BorderSizePixel=0,BackgroundColor3=theme.Line,
        Position=UDim2.fromOffset(0,57),Size=UDim2.new(1,0,0,1)},main)
    local sidebar=new("ScrollingFrame",{Name="Sidebar",BackgroundTransparency=1,
        BorderSizePixel=0,Position=UDim2.fromOffset(0,58),Size=UDim2.new(0,204,1,-58),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        ScrollBarImageColor3=theme.Red},main)
    padding(sidebar,8);list(sidebar,4)
    local divider=new("Frame",{BorderSizePixel=0,BackgroundColor3=theme.Line,BackgroundTransparency=1,
        Position=UDim2.fromOffset(204,58),Size=UDim2.new(0,1,1,-58)},main)
    local content=new("Frame",{Name="Content",BackgroundColor3=Color3.fromRGB(11,11,11),BackgroundTransparency=0,
        BorderSizePixel=0,ClipsDescendants=true,Position=UDim2.fromOffset(205,64),Size=UDim2.new(1,-213,1,-72)},main)
    corner(content,12)
    local restore=button(gui,"",{Name="OpenNexoraHub",BackgroundTransparency=1,
        Position=UDim2.fromOffset(18,110),Size=UDim2.fromOffset(56,56),Visible=false})
    restore.Parent=bounds
    local restoreMark=logo(restore,48);restoreMark.Position=UDim2.fromOffset(4,4)
    local resizeHandle=button(main,"",{Name="ResizeHandle",BackgroundTransparency=1,
        AnchorPoint=Vector2.new(1,1),Position=UDim2.new(1,-2,1,-2),ZIndex=15})
    local gripLines={}
    for i=1,3 do
        gripLines[i]=new("Frame",{BorderSizePixel=0,BackgroundColor3=theme.Muted,
            AnchorPoint=Vector2.new(1,0.5),Rotation=-45,ZIndex=15},resizeHandle)
    end
    local designSize=Vector2.new(600,390)
    local desktopScale=new("UIScale",{Name="DesktopScale",Scale=1},main)
    window.UIElements.Scale=desktopScale
    local requestedScale
    local restorePositioned=false
    local function viewport()
        return bounds.AbsoluteSize
    end
    local function fit()
        local screen=viewport()
        if screen.X<=24 or screen.Y<=24 then return end
        local maxW,maxH=screen.X-24,screen.Y-24
        local availableScale=math.min(maxW/designSize.X,maxH/designSize.Y)
        local factor=window.Expanded and availableScale
            or math.min(requestedScale or 1,availableScale)
        desktopScale.Scale=math.max(0.01,factor)
        main.Size=UDim2.fromOffset(designSize.X,designSize.Y)
        local width,height=designSize.X*desktopScale.Scale,designSize.Y*desktopScale.Scale
        local sidebarWidth=168
        sidebar.Size=UDim2.new(0,sidebarWidth,1,-58)
        divider.Position=UDim2.fromOffset(sidebarWidth,58)
        content.Position=UDim2.fromOffset(sidebarWidth+2,64)
        content.Size=UDim2.new(1,-sidebarWidth-10,1,-72)
        resizeHandle.Size=UDim2.fromOffset(32,32)
        for i,line in ipairs(gripLines) do
            line.Size=UDim2.fromOffset(4+i*3,1)
            line.Position=UDim2.new(1,-6,1,-(3+i*4))
        end
        local halfW,halfH=width/2,height/2
        local x=main.Position.X.Scale*screen.X+main.Position.X.Offset
        local y=main.Position.Y.Scale*screen.Y+main.Position.Y.Offset
        main.Position=UDim2.fromOffset(math.clamp(x,halfW+8,math.max(halfW+8,screen.X-halfW-8)),
            math.clamp(y,halfH+8,math.max(halfH+8,screen.Y-halfH-8)))
        if not restorePositioned then
            restore.Position=UDim2.fromOffset((screen.X-56)/2,math.max(0,screen.Y*0.18-28))
            restorePositioned=true
        end
        restore.Position=UDim2.fromOffset(math.clamp(restore.Position.X.Offset,0,math.max(0,screen.X-56)),
            math.clamp(restore.Position.Y.Offset,0,math.max(0,screen.Y-56)))
    end
    connect(bounds:GetPropertyChangedSignal("AbsoluteSize"),fit)
    fit()
    local resizePointer,resizeStart,resizeSize,resizePosition
    connect(resizeHandle.InputBegan,function(input)
        if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
        resizePointer=input;resizeStart=input.Position
        resizeSize=Vector2.new(designSize.X*desktopScale.Scale,designSize.Y*desktopScale.Scale)
        resizePosition=main.Position
        window.Expanded=false
    end)
    connect(Input.InputChanged,function(input)
        if not resizePointer then return end
        if resizePointer.UserInputType==Enum.UserInputType.Touch and input~=resizePointer then return end
        if resizePointer.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.MouseMovement then return end
        local delta=input.Position-resizeStart
        local screen=viewport()
        local maxW,maxH=screen.X-24,screen.Y-24
        if maxW<=0 or maxH<=0 then return end
        local availableScale=math.min(maxW/designSize.X,maxH/designSize.Y)
        local change=math.abs(delta.X/designSize.X)>=math.abs(delta.Y/designSize.Y)
            and delta.X/designSize.X or delta.Y/designSize.Y
        requestedScale=math.clamp(resizeSize.X/designSize.X+change,
            math.min(0.5,availableScale),availableScale)
        main.Position=UDim2.fromOffset(resizePosition.X.Offset+(designSize.X*requestedScale-resizeSize.X)/2,
            resizePosition.Y.Offset+(designSize.Y*requestedScale-resizeSize.Y)/2)
        fit()
    end)
    connect(Input.InputEnded,function(input) if input==resizePointer then resizePointer=nil end end)
    connect(Input.WindowFocusReleased,function() resizePointer=nil end)
    local function drag(handle,target,activated)
        local start,origin,pointer,moved
        connect(handle.InputBegan,function(input)
            if input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch then return end
            start=input.Position;origin=target.Position;pointer=input;moved=false
        end)
        connect(Input.InputChanged,function(input)
            if not pointer then return end
            if pointer.UserInputType==Enum.UserInputType.Touch and input~=pointer then return end
            if pointer.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.MouseMovement then return end
            local delta=input.Position-start
            if delta.Magnitude>5 then moved=true end
            target.Position=UDim2.new(origin.X.Scale,origin.X.Offset+delta.X,
                origin.Y.Scale,origin.Y.Offset+delta.Y)
        end)
        connect(Input.InputEnded,function(input)
            if input~=pointer then return end
            pointer=nil;fit()
            if activated and not moved then activated() end
        end)
    end
    header.Active=true
    drag(header,main)
    function window:Open() main.Visible=true;restore.Visible=false end
    function window:Close() main.Visible=false;restore.Visible=true end
    function window:OnClose(handler) self.CloseHandler=handler end
    local closeDialog
    function window:RequestClose()
        if closeDialog then return end
        local overlay=new("Frame",{Name="CloseConfirmation",Size=UDim2.fromScale(1,1),
            BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=0.25,ZIndex=30},main)
        closeDialog=overlay
        button(overlay,"",{BackgroundTransparency=1,Size=UDim2.fromScale(1,1),ZIndex=30})
        local dialog=new("Frame",{AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),
            Size=UDim2.new(1,-24,1,-24),BackgroundColor3=theme.Main,BorderSizePixel=0,ZIndex=31},overlay)
        new("UISizeConstraint",{MaxSize=Vector2.new(380,190)},dialog)
        corner(dialog,10);outline(dialog).Color=theme.Red
        text(dialog,"Tutup NexoraHub?",16,{Position=UDim2.fromOffset(16,12),
            Size=UDim2.new(1,-32,0,26),FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),ZIndex=32})
        local message=text(dialog,"Hentikan semua fitur NexoraHub yang berjalan dan tutup tampilan?",13,{
            Position=UDim2.fromOffset(16,45),Size=UDim2.new(1,-32,1,-111),
            TextWrapped=true,TextColor3=theme.Muted,ZIndex=32})
        local cancel=button(dialog,"Batal",{Position=UDim2.new(0,16,1,-54),
            Size=UDim2.new(0.5,-22,0,38),ZIndex=32})
        local confirm=button(dialog,"Hentikan & Tutup",{Position=UDim2.new(0.5,6,1,-54),
            Size=UDim2.new(0.5,-22,0,38),BackgroundColor3=theme.Red,TextColor3=Color3.new(0,0,0),ZIndex=32})
        corner(cancel,6);corner(confirm,6)
        cancel.Activated:Connect(function()
            if self.Closing then return end
            overlay:Destroy();closeDialog=nil
        end)
        confirm.Activated:Connect(function()
            if self.Closing then return end
            if not self.CloseHandler then message.Text="NexoraHub masih memuat. Coba lagi sebentar lagi.";return end
            self.Closing=true
            message.Text="Menghentikan NexoraHub..."
            local ok,err=pcall(self.CloseHandler)
            if not ok then
                self.Closing=false
                message.Text="Gagal menghentikan sepenuhnya. Coba Hentikan & Tutup lagi."
                warn("[NexoraUI] Shutdown:",err)
                return
            end
            self:Destroy()
        end)
    end
    function window:EditOpenButton(config)
        restore.Visible=not main.Visible and config.Enabled~=false
    end
    connect(minimize.Activated,function() window:Close() end)
    connect(close.Activated,function() window:RequestClose() end)
    connect(maximize.Activated,function() window.Expanded=not window.Expanded;fit() end)
    drag(restore,restore,function() window:Open() end)
    function window:Destroy() gui:Destroy() end
    connect(gui.Destroying,function()
        for _,connection in ipairs(connections) do connection:Disconnect() end
        table.clear(connections)
    end)
    -- Window:Tab{Title, Icon, Sub?, Desc?, PageTitle?}
    --   Sub  = teks kecil di bawah nama tab (sidebar)
    --   Desc = penjelasan satu-dua kalimat di atas halaman tab
    function window:Tab(config)
        local title=config.Title
        if self.Tabs[title] then return self.Tabs[title] end
        local index=tabOrder[title]
        local subtitle=config.Sub
        local rowHeight=subtitle and 48 or 38
        local row=button(sidebar,"",{Size=UDim2.new(1,0,0,rowHeight),
            LayoutOrder=index or 100,BackgroundTransparency=1,AutoButtonColor=false})
        corner(row,10)
        local accent=new("Frame",{BorderSizePixel=0,BackgroundColor3=theme.Red,
            Size=UDim2.fromOffset(3,28),Position=UDim2.fromOffset(0,(rowHeight-28)/2),Visible=false},row)
        local iconY=(rowHeight-26)/2
        local premiumIndex=options.Premium==true and premiumIconMap[title]
        local premiumImage=premiumIndex and premiumAtlas()
        local tabIcon
        if premiumImage then
            local cell=premiumIndex-1
            tabIcon=new("ImageLabel",{Name="PremiumTabIcon",BackgroundTransparency=1,Image=premiumImage,
                ImageRectOffset=Vector2.new((cell%5)*48,math.floor(cell/5)*48),ImageRectSize=Vector2.new(48,48),
                Position=UDim2.fromOffset(10,iconY),Size=UDim2.fromOffset(26,26),ImageColor3=theme.Muted},row)
        elseif index and assets().Atlas then
            tabIcon=new("ImageLabel",{BackgroundTransparency=1,Image=images.Atlas,ImageColor3=theme.Muted,
                ImageRectOffset=Vector2.new(((index-1)%5)*48,math.floor((index-1)/5)*48),
                ImageRectSize=Vector2.new(48,48),Position=UDim2.fromOffset(10,iconY),
                Size=UDim2.fromOffset(26,26)},row)
        else
            text(row,index and tostring(index) or "!",14,{Position=UDim2.fromOffset(10,0),Size=UDim2.fromOffset(26,rowHeight),TextColor3=theme.Red})
        end
        local label=text(row,title,14,{Position=UDim2.fromOffset(43,subtitle and 7 or 0),TextColor3=theme.Muted,
            Size=subtitle and UDim2.new(1,-46,0,18) or UDim2.new(1,-46,1,0),
            FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),
            TextWrapped=not subtitle,TextTruncate=subtitle and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None})
        local subLabel
        if subtitle then
            subLabel=text(row,subtitle,11,{Name="TabSub",Position=UDim2.fromOffset(43,26),Size=UDim2.new(1,-46,0,16),
                TextColor3=Color3.fromRGB(150,150,150),TextTruncate=Enum.TextTruncate.AtEnd})
        end
        local page=new("ScrollingFrame",{BackgroundTransparency=1,BorderSizePixel=0,
            Size=UDim2.fromScale(1,1),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
            ScrollBarThickness=4,ScrollBarImageColor3=theme.Red,Visible=false},content)
        padding(page,12);list(page,14)
        if config.Desc then
            local head=new("Frame",{Name="PageHeader",BackgroundTransparency=1,LayoutOrder=-100,
                Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y},page)
            list(head,2)
            text(head,config.PageTitle or title,20,{Name="PageTitle",LayoutOrder=1,Size=UDim2.new(1,0,0,28)})
            text(head,config.Desc,12,{Name="PageDesc",LayoutOrder=2,Size=UDim2.new(1,0,0,0),
                AutomaticSize=Enum.AutomaticSize.Y,TextWrapped=true,TextYAlignment=Enum.TextYAlignment.Top,
                TextColor3=theme.Muted})
        end
        local tab={Page=page,Row=row,PremiumIcon=tabIcon,Label=label,SubLabel=subLabel}
        function tab:Select()
            for _,other in pairs(window.Tabs) do
                other.Page.Visible=false;other.Row.BackgroundTransparency=1;other.Accent.Visible=false
                if other.PremiumIcon then other.PremiumIcon.ImageColor3=theme.Muted end
                if other.Label then other.Label.TextColor3=theme.Muted end
                if other.SubLabel then other.SubLabel.TextColor3=Color3.fromRGB(150,150,150) end
            end
            page.Visible=true;row.BackgroundTransparency=0;row.BackgroundColor3=theme.Text;accent.Visible=false
            label.TextColor3=Color3.new(0,0,0)
            if subLabel then subLabel.TextColor3=Color3.fromRGB(70,70,70) end
            if tabIcon then tabIcon.ImageColor3=Color3.new(0,0,0) end
        end
        if tabIcon then tabIcon.ImageColor3=theme.Muted end
        tab.Accent=accent
        connect(row.Activated,function() tab:Select() end)
        -- Kartu identitas di puncak halaman: foto, nama, @username, dan label (chip).
        -- info = {Image, Title, Subtitle, Chips={{Text=,Filled=}}}
        function tab:Hero(info)
            local frame=new("Frame",{Name="Hero",BackgroundColor3=Color3.fromRGB(18,18,18),BorderSizePixel=0,
                LayoutOrder=-50,Size=UDim2.new(1,0,0,98)},page)
            corner(frame,12);outline(frame)
            local avatar=new("ImageLabel",{Name="Avatar",BackgroundColor3=Color3.fromRGB(34,34,34),BorderSizePixel=0,
                Image=info.Image or "",Position=UDim2.fromOffset(16,17),Size=UDim2.fromOffset(64,64)},frame)
            corner(avatar,32)
            local name=text(frame,info.Title,19,{Name="HeroName",Position=UDim2.fromOffset(96,12),
                Size=UDim2.new(1,-112,0,28),TextTruncate=Enum.TextTruncate.AtEnd})
            local sub=text(frame,info.Subtitle,13,{Name="HeroSub",Position=UDim2.fromOffset(96,40),
                Size=UDim2.new(1,-112,0,20),TextColor3=theme.Muted,TextTruncate=Enum.TextTruncate.AtEnd})
            local chips=new("Frame",{Name="HeroChips",BackgroundTransparency=1,Position=UDim2.fromOffset(96,66),
                Size=UDim2.new(1,-112,0,22)},frame)
            new("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6),
                SortOrder=Enum.SortOrder.LayoutOrder,VerticalAlignment=Enum.VerticalAlignment.Center},chips)
            for i,chip in ipairs(info.Chips or {}) do
                local filled=chip.Filled==true
                local pill=new("TextLabel",{Name="Chip",LayoutOrder=i,AutomaticSize=Enum.AutomaticSize.X,
                    Size=UDim2.fromOffset(0,22),BackgroundColor3=theme.Text,BackgroundTransparency=filled and 0 or 1,
                    BorderSizePixel=0,Text=chip.Text,TextSize=11,
                    TextColor3=filled and Color3.new(0,0,0) or theme.Text,
                    FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold)},chips)
                corner(pill,11)
                new("UIPadding",{PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,10)},pill)
                if not filled then outline(pill).Color=theme.Muted end
            end
            return {Frame=frame,SetTitle=function(_,value) name.Text=tostring(value or "") end,
                SetSubtitle=function(_,value) sub.Text=tostring(value or "") end}
        end
        -- Section{Title, Desc?, Opened?, Order?}
        --   Desc  = satu kalimat tentang fungsi bagian ini (di bawah judul)
        --   Order = urutan tampil antar-section di halaman (kecil = di atas)
        --   Toggle dengan Master=true membuat label ON/OFF muncul di kepala section.
        function tab:Section(config)
            local frame=new("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,0),
                AutomaticSize=Enum.AutomaticSize.Y,LayoutOrder=config.Order or 0},page)
            list(frame,6)
            local hasDesc=config.Desc~=nil and config.Desc~=""
            local sectionHeader=new("Frame",{Name="SectionHeader",LayoutOrder=0,BackgroundTransparency=1,
                Size=UDim2.new(1,0,0,hasDesc and 48 or 28)},frame)
            local titleReserve=36
            local titleLabel=text(sectionHeader,config.Title or "",14,{Name="SectionTitle",
                Position=UDim2.fromOffset(6,hasDesc and 4 or 0),Size=UDim2.new(1,-titleReserve-6,0,hasDesc and 20 or 28),
                TextTruncate=Enum.TextTruncate.AtEnd})
            local descLabel
            if hasDesc then
                descLabel=text(sectionHeader,config.Desc,12,{Name="SectionDesc",Position=UDim2.fromOffset(6,25),
                    Size=UDim2.new(1,-42,0,18),TextColor3=theme.Muted,TextWrapped=true,
                    TextYAlignment=Enum.TextYAlignment.Top})
            end
            local hit=button(sectionHeader,"",{Name="SectionHit",BackgroundTransparency=1,
                Size=UDim2.fromScale(1,1),AutoButtonColor=false,ZIndex=2})
            local caret=new("Frame",{Name="SectionCaret",AnchorPoint=Vector2.new(.5,.5),
                Position=UDim2.new(1,-16,0,14),Size=UDim2.fromOffset(12,12),ZIndex=3,
                BackgroundTransparency=1,Rotation=config.Opened~=false and 90 or 0},sectionHeader)
            for _,side in ipairs({-1,1}) do
                new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(6,6+side*2.5),
                    Size=UDim2.fromOffset(7,2),Rotation=-side*45,BorderSizePixel=0,ZIndex=4,
                    BackgroundColor3=theme.Muted},caret)
            end
            local function headerLayout()
                if not descLabel then return end
                local width=math.max(60,sectionHeader.AbsoluteSize.X/desktopScale.Scale-48)
                local height=measure(descLabel,descLabel.Text,12,width).Y
                descLabel.Size=UDim2.new(1,-42,0,height)
                sectionHeader.Size=UDim2.new(1,0,0,25+height+6)
            end
            if descLabel then
                connect(sectionHeader:GetPropertyChangedSignal("AbsoluteSize"),headerLayout)
                connect(descLabel:GetPropertyChangedSignal("Text"),headerLayout)
                headerLayout()
            end
            -- Label ON/OFF di kepala section (hanya jika ada toggle Master).
            local masters,pill,pillStroke={}
            local function refreshState()
                if not pill then return end
                local active=false
                for _,control in ipairs(masters) do if control.Value==true then active=true;break end end
                pill.Text=active and "ON" or "OFF"
                pill.BackgroundTransparency=active and 0 or 1
                pill.TextColor3=active and Color3.new(0,0,0) or theme.Muted
                pillStroke.Transparency=active and 1 or 0
            end
            local function ensurePill()
                if pill then return end
                pill=new("TextLabel",{Name="SectionState",AnchorPoint=Vector2.new(1,0),
                    Position=UDim2.new(1,-34,0,4),Size=UDim2.fromOffset(40,20),BackgroundColor3=theme.Text,
                    BorderSizePixel=0,Text="OFF",TextSize=11,TextColor3=theme.Muted,ZIndex=3,
                    FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold)},sectionHeader)
                corner(pill,10)
                pillStroke=outline(pill);pillStroke.Color=theme.Muted
                titleLabel.Size=UDim2.new(1,-titleReserve-52,0,hasDesc and 20 or 28)
                refreshState()
            end
            local body=new("Frame",{Name="SectionBody",LayoutOrder=1,BackgroundColor3=Color3.fromRGB(18,18,18),
                BorderSizePixel=0,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,Visible=config.Opened~=false},frame)
            corner(body,12);outline(body);list(body,2)
            new("UIPadding",{PaddingLeft=UDim.new(0,6),PaddingRight=UDim.new(0,6),PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4)},body)
            connect(hit.Activated,function() body.Visible=not body.Visible;caret.Rotation=body.Visible and 90 or 0 end)
            local section={}
            -- Dasar semua baris. opts = {right=lebar kolom kanan, kind=..., area=bool}
            local function card(config,opts)
                opts=opts or {}
                local rightReserve=opts.right or 0
                local row=new("Frame",{BackgroundColor3=theme.Card,BackgroundTransparency=1,BorderSizePixel=0,Size=UDim2.new(1,0,0,64)},body)
                corner(row,4)
                local stroke=outline(row);stroke.Transparency=1
                new("Frame",{Name="ContentDivider",BackgroundColor3=Color3.fromRGB(36,36,36),BorderSizePixel=0,
                    AnchorPoint=Vector2.new(0,1),Position=UDim2.new(0,12,1,0),Size=UDim2.new(1,-24,0,1)},row)
                local titleValue=tostring(config.Title or "")
                local kind=(titleValue=="Filter Drop" or titleValue=="Drop Filter") and "filter" or opts.kind or "other"
                serialCounter+=1
                local record={row=row,title=titleValue,kind=kind,serial=serialCounter,group=config.Group}
                row.LayoutOrder=record.serial
                row:SetAttribute("NexoraControlKind",kind);row:SetAttribute("NexoraControlTitle",titleValue)
                if config.Group then row:SetAttribute("NexoraControlGroup",config.Group) end
                table.insert(rowRecords,record)
                if record.group then
                    connect(row:GetPropertyChangedSignal("Visible"),function() window:RequestArrange() end)
                end
                window:RequestArrange()
                local inline=config.Inline==true
                local title=text(row,config.Title,inline and 13 or 14,{Position=UDim2.fromOffset(13,11),FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),TextColor3=inline and theme.Muted or Color3.fromRGB(255,255,255),
                    Size=UDim2.new(1,-26-rightReserve,0,18),TextWrapped=true,TextYAlignment=Enum.TextYAlignment.Top})
                local desc=text(row,config.Desc,inline and 13 or 12,{Position=UDim2.fromOffset(13,32),TextColor3=inline and theme.Text or Color3.fromRGB(160,160,160),
                    Size=UDim2.new(1,-26-rightReserve,0,18),TextWrapped=true,TextYAlignment=Enum.TextYAlignment.Top})
                local area
                if opts.area then
                    area=new("Frame",{BackgroundTransparency=1},row)
                end
                local bar,fill
                if config.Progress~=nil then
                    bar=new("Frame",{Name="Progress",BorderSizePixel=0,BackgroundColor3=Color3.fromRGB(48,48,48),
                        AnchorPoint=Vector2.new(0,1),Position=UDim2.new(0,13,1,-10),Size=UDim2.new(1,-26,0,4)},row)
                    corner(bar,2)
                    fill=new("Frame",{BorderSizePixel=0,BackgroundColor3=theme.Text,
                        Size=UDim2.fromScale(math.clamp(tonumber(config.Progress) or 0,0,1),1)},bar)
                    corner(fill,2)
                end
                local function layout()
                    local logicalWidth=row.AbsoluteSize.X/desktopScale.Scale
                    if inline then
                        local columns=math.max(60,logicalWidth-26)
                        local leftWidth=math.floor(columns*0.4)
                        local rightWidth=columns-leftWidth-10
                        local titleH=math.max(18,measure(title,title.Text,13,leftWidth).Y)
                        local descH=math.max(18,measure(desc,desc.Text,13,rightWidth).Y)
                        title.Position=UDim2.fromOffset(13,13);title.Size=UDim2.fromOffset(leftWidth,titleH)
                        desc.Position=UDim2.fromOffset(13+leftWidth+10,13);desc.Size=UDim2.fromOffset(rightWidth,descH)
                        row.Size=UDim2.new(1,0,0,math.max(46,26+math.max(titleH,descH)+(bar and 14 or 0)))
                        return
                    end
                    local stacked=area and logicalWidth<430
                    local reserved=stacked and 0 or rightReserve
                    local width=math.max(24,logicalWidth-26-reserved)
                    local titleH=math.max(18,measure(title,title.Text,title.TextSize,width).Y)
                    local descH=desc.Text~="" and measure(desc,desc.Text,12,width).Y+4 or 0
                    title.Size=UDim2.new(1,-26-reserved,0,titleH)
                    desc.Position=UDim2.fromOffset(13,13+titleH+4)
                    desc.Size=UDim2.new(1,-26-reserved,0,descH)
                    local height=26+titleH+(descH>0 and descH+4 or 0)
                    if area then
                        area.AnchorPoint=stacked and Vector2.new(0,0) or Vector2.new(1,0.5)
                        area.Position=stacked and UDim2.fromOffset(13,height-2) or UDim2.new(1,-13,0.5,0)
                        area.Size=stacked and UDim2.new(1,-26,0,36) or UDim2.fromOffset(rightReserve-20,36)
                        if stacked then height+=46 end
                    end
                    if bar then height+=14 end
                    row.Size=UDim2.new(1,0,0,math.max(54,height))
                end
                connect(row:GetPropertyChangedSignal("AbsoluteSize"),layout)
                connect(title:GetPropertyChangedSignal("Text"),layout)
                connect(desc:GetPropertyChangedSignal("Text"),layout)
                local control={Frame=row,Area=area}
                function control:SetDesc(value) desc.Text=tostring(value or "");layout() end
                function control:SetTitle(value)
                    value=tostring(value or "")
                    if record.title~=value then
                        record.title=value;row:SetAttribute("NexoraControlTitle",value);window:RequestArrange()
                    end
                    title.Text=value;layout()
                end
                function control:SetProgress(value)
                    if fill then fill.Size=UDim2.fromScale(math.clamp(tonumber(value) or 0,0,1),1) end
                end
                function control:SetReserve(value) rightReserve=value;layout() end
                function control:Destroy() row:Destroy() end
                layout()
                return control,row,stroke
            end
            function section:Paragraph(config) return (card(config,{kind="other"})) end
            -- Button{Title, Desc?, Action?, Primary?, Callback}
            --   Action = tulisan tombol di kanan ("Atur", "Refresh", "Salin"...). Tanpa Action
            --   tampil panah lama. Primary=true membuat tombol terisi putih.
            function section:Button(config)
                local action=config.Action
                local hasAction=type(action)=="string" and action~=""
                local control,row,stroke=card(config,{right=hasAction and 110 or 32,kind="other"})
                local pill
                if hasAction then
                    local primary=config.Primary==true
                    pill=new("TextLabel",{Name="ActionPill",AnchorPoint=Vector2.new(1,0.5),
                        Position=UDim2.new(1,-13,0.5,0),AutomaticSize=Enum.AutomaticSize.X,Size=UDim2.fromOffset(0,28),
                        BackgroundColor3=primary and theme.Text or Color3.fromRGB(34,34,34),BorderSizePixel=0,
                        Text=action,TextSize=12,TextColor3=primary and Color3.new(0,0,0) or theme.Text,
                        FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold)},row)
                    corner(pill,14)
                    new("UIPadding",{PaddingLeft=UDim.new(0,14),PaddingRight=UDim.new(0,14)},pill)
                    if not primary then outline(pill).Color=Color3.fromRGB(80,80,80) end
                    local function reserve()
                        control:SetReserve(math.clamp(pill.AbsoluteSize.X/desktopScale.Scale,40,150)+30)
                    end
                    connect(pill:GetPropertyChangedSignal("AbsoluteSize"),reserve)
                    reserve()
                else
                    text(row,"›",24,{Position=UDim2.new(1,-35,0,0),Size=UDim2.new(0,26,1,0),TextColor3=theme.Muted})
                end
                local hit=button(row,"",{BackgroundTransparency=1,Size=UDim2.fromScale(1,1)})
                local clickCount=0
                connect(hit.Activated,function()
                    clickCount+=1
                    local click=clickCount
                    row.BackgroundColor3=theme.Selected;row.BackgroundTransparency=.35
                    stroke.Color=theme.Red
                    if pill and config.Primary~=true then pill.BackgroundColor3=theme.Selected end
                    task.delay(0.18,function()
                        if click~=clickCount or not row.Parent then return end
                        row.BackgroundColor3=theme.Card;row.BackgroundTransparency=1
                        stroke.Color=theme.Line
                        if pill and config.Primary~=true then pill.BackgroundColor3=Color3.fromRGB(34,34,34) end
                    end)
                    callback(config)
                end)
                return control
            end
            -- Toggle{Title, Desc?, Value?, Master?, Callback}
            --   Master=true: toggle utama fitur; kartunya menyala saat ON dan status ON/OFF
            --   muncul di kepala section (terlihat walau section dilipat).
            function section:Toggle(config)
                local control,row,stroke=card(config,{right=100,kind="toggle"})
                local master=config.Master==true
                local track=button(row,"",{AnchorPoint=Vector2.new(1,0.5),Position=UDim2.new(1,-13,0.5,0),Size=UDim2.fromOffset(44,24)})
                corner(track,12)
                local dot=new("Frame",{BorderSizePixel=0,BackgroundColor3=theme.Text,Size=UDim2.fromOffset(18,18)},track)
                corner(dot,9)
                local stateLabel=text(row,"OFF",11,{Name="ToggleState",AnchorPoint=Vector2.new(1,0.5),
                    Position=UDim2.new(1,-63,0.5,0),Size=UDim2.fromOffset(30,18),
                    TextXAlignment=Enum.TextXAlignment.Right,TextColor3=Color3.fromRGB(140,140,140)})
                local value=config.Value==true
                local function render()
                    track.BackgroundColor3=value and theme.Green or theme.Line
                    dot.BackgroundColor3=value and Color3.new(0,0,0) or theme.Text
                    dot.Position=UDim2.fromOffset(value and 23 or 3,3)
                    stateLabel.Text=value and "ON" or "OFF"
                    stateLabel.TextColor3=value and theme.Text or Color3.fromRGB(140,140,140)
                    if master then
                        row.BackgroundColor3=theme.Card;row.BackgroundTransparency=value and 0 or 1
                        stroke.Color=theme.Text;stroke.Transparency=value and 0.45 or 1
                    end
                    refreshState()
                end
                function control:Set(nextValue,emit)
                    value=nextValue==true;self.Value=value;render()
                    if emit~=false then callback(config,value) end
                end
                connect(track.Activated,function() control:Set(not value) end)
                control.Value=value
                if master then table.insert(masters,control);ensurePill() end
                render()
                return control
            end
            function section:Input(config)
                local control,row=card(config,{right=190,area=true,kind="other"})
                local field=new("TextBox",{Text=tostring(config.Value or ""),PlaceholderText=config.Placeholder or "",
                    ClearTextOnFocus=false,TextColor3=theme.Text,PlaceholderColor3=theme.Muted,TextSize=13,FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),
                    BackgroundColor3=Color3.fromRGB(28,28,28),BorderSizePixel=0,AnchorPoint=Vector2.new(1,0.5),
                    Position=UDim2.new(1,0,0.5,0),Size=UDim2.new(1,0,0,32)},control.Area)
                corner(field,6);local border=outline(field,Color3.fromRGB(80,80,80));border.Transparency=.15;padding(field,7)
                function control:Set(value) field.Text=tostring(value or "");callback(config,field.Text) end
                connect(field.FocusLost,function() callback(config,field.Text) end)
                return control
            end
            function section:Slider(config)
                local control,row=card(config,{right=200,area=true,kind="slider"})
                local range=config.Value
                local minimum,maximum=range.Min,range.Max
                local step=config.Step or 1
                local field=new("TextBox",{Text="",ClearTextOnFocus=false,TextColor3=theme.Text,TextSize=12,FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),
                    BackgroundColor3=Color3.fromRGB(28,28,28),BorderSizePixel=0,Position=UDim2.new(1,-52,0.5,-13),Size=UDim2.fromOffset(52,26)},control.Area)
                corner(field,5)
                local track=button(control.Area,"",{Position=UDim2.new(0,0,0.5,-3),Size=UDim2.new(1,-68,0,6),BackgroundColor3=theme.Line})
                corner(track,3)
                local fill=new("Frame",{BorderSizePixel=0,BackgroundColor3=theme.Red,Size=UDim2.fromScale(0,1)},track)
                corner(fill,3)
                local value=minimum
                function control:Set(inputValue,silent)
                    local number=tonumber(inputValue)
                    if not number or number~=number then field.Text=tostring(value);return end
                    value=math.clamp(minimum+math.floor((number-minimum)/step+0.5)*step,minimum,maximum)
                    self.Value=value;field.Text=tostring(value)
                    fill.Size=UDim2.fromScale(maximum>minimum and (value-minimum)/(maximum-minimum) or 0,1)
                    if not silent then callback(config,value) end
                end
                local pointer
                local function update(input)
                    local ratio=math.clamp((input.Position.X-track.AbsolutePosition.X)/math.max(1,track.AbsoluteSize.X),0,1)
                    control:Set(minimum+ratio*(maximum-minimum))
                end
                local hit=button(control.Area,"",{BackgroundTransparency=1,Position=UDim2.new(0,-6,0.5,-18),Size=UDim2.new(1,-62,0,36)})
                connect(hit.InputBegan,function(input)
                    if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then pointer=input;update(input) end
                end)
                connect(Input.InputChanged,function(input)
                    if pointer and (input==pointer or (pointer.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseMovement)) then update(input) end
                end)
                connect(Input.InputEnded,function(input) if input==pointer then pointer=nil end end)
                connect(field.FocusLost,function() control:Set(field.Text) end)
                control:Set(range.Default or minimum,true)
                return control
            end
            function section:Dropdown(config)
                local control,row=card(config,{right=190,area=true,kind="other"})
                control.Values=config.Values or {}
                local chosen=config.Multi and {} or config.Value
                if config.Multi then
                    for key,value in pairs(type(config.Value)=="table" and config.Value or {}) do
                        chosen[type(key)=="number" and value or key]=type(key)=="number" or value==true
                    end
                end
                local selectButton=button(control.Area,"",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,0,.5,0),Size=UDim2.new(1,0,0,32),
                    BackgroundColor3=Color3.fromRGB(28,28,28),TextColor3=Color3.fromRGB(255,255,255),TextSize=13,
                    TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
                corner(selectButton,6);local border=outline(selectButton,Color3.fromRGB(80,80,80));border.Transparency=.15;padding(selectButton,7)
                local fieldPadding=selectButton:FindFirstChildOfClass("UIPadding")
                fieldPadding.PaddingLeft=UDim.new(0,10);fieldPadding.PaddingRight=UDim.new(0,28)
                local arrow=new("Frame",{Name="DropdownChevron",BackgroundTransparency=1,AnchorPoint=Vector2.new(.5,.5),
                    Position=UDim2.new(1,14,.5,0),Size=UDim2.fromOffset(12,12),ZIndex=2},selectButton)
                for _,side in ipairs({-1,1}) do
                    new("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(6+side*2.5,6),Size=UDim2.fromOffset(7,2),
                        Rotation=-side*45,BorderSizePixel=0,BackgroundColor3=Color3.fromRGB(255,255,255),ZIndex=2},arrow)
                end
                local function render()
                    if config.Multi then
                        local labels={}
                        for _,value in ipairs(control.Values) do if chosen[value] then labels[#labels+1]=tostring(value) end end
                        selectButton.Text=#labels>0 and table.concat(labels,", ") or "—"
                    else selectButton.Text=tostring(chosen or "—") end
                    control.Value=chosen
                end
                local function notify()
                    if config.Multi then
                        local result={}
                        for _,value in ipairs(control.Values) do if chosen[value] then result[#result+1]=value end end
                        callback(config,result)
                    else callback(config,chosen) end
                end
                function control:Select(value)
                    if config.Multi then
                        chosen={}
                        for key,val in pairs(type(value)=="table" and value or {}) do
                            chosen[type(key)=="number" and val or key]=type(key)=="number" or val==true
                        end
                    else chosen=value end
                    render()
                end
                control.Set=control.Select
                local rebuild
                function control:Refresh(values)
                    self.Values=values.Values or values
                    if values.Values and values.Value~=nil then self:Select(values.Value) end
                    render()
                    if rebuild then rebuild() end
                end
                local modal
                local function dismiss() if modal then modal:Destroy();modal=nil;rebuild=nil end end
                connect(selectButton.Activated,function()
                    if modal then dismiss();return end
                    modal=new("Frame",{Name="DropdownOverlay",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,ZIndex=20},main)
                    local backdrop=button(modal,"",{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=0.25,ZIndex=20})
                    local dialog=new("Frame",{Size=UDim2.new(1,-24,1,-24),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),BackgroundColor3=theme.Main,BorderSizePixel=0,ZIndex=21},modal)
                    new("UISizeConstraint",{MaxSize=Vector2.new(440,350)},dialog)
                    corner(dialog,10);outline(dialog).Color=theme.Red
                    text(dialog,config.Title,16,{Position=UDim2.fromOffset(14,10),Size=UDim2.new(1,-70,0,28),ZIndex=22,FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold)})
                    local done=button(dialog,"×",{Position=UDim2.new(1,-44,0,6),Size=UDim2.fromOffset(36,36),ZIndex=22,BackgroundTransparency=1,TextSize=24})
                    local search=new("TextBox",{Text="",PlaceholderText="Cari…",ClearTextOnFocus=false,
                        TextColor3=theme.Text,PlaceholderColor3=theme.Muted,TextSize=14,FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),
                        BackgroundColor3=theme.Card,BorderSizePixel=0,Position=UDim2.fromOffset(14,48),Size=UDim2.new(1,-28,0,34),ZIndex=22},dialog)
                    corner(search,6);padding(search,8)
                    local choices=new("ScrollingFrame",{BackgroundTransparency=1,BorderSizePixel=0,
                        Position=UDim2.fromOffset(14,92),Size=UDim2.new(1,-28,1,-106),CanvasSize=UDim2.new(),
                        AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,ScrollBarImageColor3=theme.Red,ZIndex=22},dialog)
                    list(choices,4)
                    rebuild=function()
                        for _,child in ipairs(choices:GetChildren()) do if child:IsA("GuiObject") then child:Destroy() end end
                        local query=search.Text:lower()
                        for _,value in ipairs(control.Values) do
                            if tostring(value):lower():find(query,1,true) then
                                local selected=config.Multi and chosen[value] or chosen==value
                                local option=button(choices,(selected and "✓  " or "")..tostring(value),{Size=UDim2.new(1,-5,0,34),ZIndex=23,BackgroundColor3=selected and theme.Selected or theme.Card,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
                                corner(option,5);padding(option,9)
                                option.Activated:Connect(function()
                                    if config.Multi then
                                        local count=0
                                        for _,enabled in pairs(chosen) do if enabled then count+=1 end end
                                        if chosen[value] and count==1 and config.AllowNone~=true then return end
                                        chosen[value]=not chosen[value];render();notify()
                                        if rebuild then rebuild() end
                                    else control:Select(value);notify();dismiss() end
                                end)
                            end
                        end
                    end
                    backdrop.Activated:Connect(dismiss);done.Activated:Connect(dismiss)
                    search:GetPropertyChangedSignal("Text"):Connect(rebuild)
                    rebuild()
                end)
                render()
                return control
            end
            return section
        end
        self.Tabs[title]=tab
        if not self.Selected then self.Selected=title;tab:Select() end
        return tab
    end
    UI.LastWindow=window
    return window
end

function UI:StyleGridPopup(frame)
    if frame:GetAttribute("NexoraGridStyled") then return end
    frame:SetAttribute("NexoraGridStyled",true)
    frame.BackgroundColor3=theme.Main
    local border=frame:FindFirstChildOfClass("UIStroke")
    if border then border.Color=theme.Line end
    for _,child in ipairs(frame:GetChildren()) do
        if child:IsA("TextLabel") then
            child.TextColor3=theme.Muted
            child.Text=child.Text:gsub("C = karakter","P = karakter")
            if child.Text:find("GRID",1,true) or child.Text:find("PRIORITY",1,true) then
                child.TextColor3=theme.Text
                child.TextSize=14
                child.TextWrapped=true
                child.TextXAlignment=Enum.TextXAlignment.Left
                child.Position=UDim2.fromOffset(48,9)
                child.Size=UDim2.new(1,-60,0,30)
            end
        elseif child:IsA("TextButton") then
            child.BackgroundColor3=child.Text=="SELESAI" and theme.Red or theme.Card
            child.TextColor3=child.Text=="SELESAI" and Color3.new(0,0,0) or theme.Text
            child.TextSize=13
            if not child:FindFirstChildOfClass("UIStroke") then outline(child) end
        elseif child:IsA("Frame") then
            for _,tile in ipairs(child:GetChildren()) do
                if tile:IsA("TextButton") then
                    local stroke=tile:FindFirstChildOfClass("UIStroke")
                        or new("UIStroke",{Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},tile)
                    tile.TextSize=18
                    local applying=false
                    local function render()
                        if applying then return end
                        applying=true
                        local value=tile.Text
                        local center=value=="C" or value=="P" or value:match(" P$")~=nil
                        local selected=value=="X" or value:match("^%d+")~=nil
                        if value=="C" then tile.Text="P" end
                        if value=="-" then tile.Text="·" end
                        tile.BackgroundColor3=selected and theme.Selected or theme.Card
                        tile.TextColor3=center and theme.Red or (selected and theme.Text or theme.Muted)
                        stroke.Color=(selected or center) and theme.Red or theme.Line
                        applying=false
                    end
                    tile:GetPropertyChangedSignal("Text"):Connect(render)
                    tile:GetPropertyChangedSignal("BackgroundColor3"):Connect(render)
                    render()
                end
            end
        end
    end
    local mark=logo(frame,26)
    mark.Name="NexoraGridLogo"
    mark.Position=UDim2.fromOffset(13,10)
    mark.ZIndex=frame.ZIndex+2
    for _,part in ipairs(mark:GetChildren()) do
        if part:IsA("GuiObject") then part.ZIndex=mark.ZIndex end
    end
end

-- Unified toast: same look for every NexoraHub notification.
-- options: Title, Content, Duration, Kind ("info"|"ok"|"warn"|"error"|"step")
-- Toasts stack upward from the bottom-right corner (max 4 visible).
local kindStyle={
    info={color=Color3.fromRGB(235,235,235),icon="i"},
    step={color=Color3.fromRGB(235,235,235),icon="»"},
    ok={color=theme.Green,icon="✓"},
    warn={color=Color3.fromRGB(200,200,200),icon="!"},
    error={color=theme.Red,icon="×"},
}
function UI:Notify(options)
    options=options or {}
    local window=self.LastWindow
    if not window or not window.Gui.Parent then return end
    self.Toasts=self.Toasts or {}
    local list=self.Toasts
    local style=kindStyle[options.Kind or ""] or kindStyle.info
    local width=300
    local content=tostring(options.Content or "")
    local lines=1
    for _ in content:gmatch("\n") do lines+=1 end
    lines+=math.floor(#content/42)
    local height=math.clamp(34+lines*15,52,190)
    local toast=new("Frame",{AnchorPoint=Vector2.new(1,1),Position=UDim2.new(1,-16,1,-16),
        Size=UDim2.fromOffset(width,height),BackgroundColor3=theme.Card,BorderSizePixel=0,ZIndex=50},window.Gui)
    corner(toast,9);outline(toast)
    local bar=new("Frame",{Size=UDim2.new(0,4,1,-12),Position=UDim2.fromOffset(5,6),
        BackgroundColor3=style.color,BorderSizePixel=0,ZIndex=51},toast)
    corner(bar,2)
    text(toast,style.icon,14,{Position=UDim2.fromOffset(15,8),Size=UDim2.fromOffset(16,20),ZIndex=51,
        FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),TextColor3=style.color,TextXAlignment=Enum.TextXAlignment.Center})
    text(toast,options.Title,14,{Position=UDim2.fromOffset(34,8),Size=UDim2.new(1,-44,0,20),ZIndex=51,
        FontFace=Font.new("rbxasset://fonts/families/Inter.json",Enum.FontWeight.SemiBold),TextTruncate=Enum.TextTruncate.AtEnd})
    text(toast,content,12,{Position=UDim2.fromOffset(34,30),Size=UDim2.new(1,-44,1,-36),TextWrapped=true,
        TextYAlignment=Enum.TextYAlignment.Top,TextColor3=theme.Muted,ZIndex=51})
    table.insert(list,1,toast)
    while #list>4 do
        local old=table.remove(list)
        if old and old.Parent then old:Destroy() end
    end
    local function layout()
        local y=-16
        for _,t in ipairs(list) do
            if t.Parent then
                t.Position=UDim2.new(1,-16,1,y)
                y-=t.Size.Y.Offset+8
            end
        end
    end
    layout()
    task.delay(options.Duration or 4,function()
        for i,t in ipairs(list) do if t==toast then table.remove(list,i);break end end
        if toast.Parent then toast:Destroy() end
        layout()
    end)
end

return UI





