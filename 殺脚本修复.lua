--[[
    殺脚本 · Logo 底色修复加载器
    作用：原样加载风御的殺脚本（fengyu.2026060.xyz/Max/fsk.lua），
         等界面出来后自动把左上角 Logo 的白色底板改回黑色。
    原脚本一个字不动，本文件只在外层做修复。
]]

local ORIG_URL = "http://fengyu.2026060.xyz/Max/fsk.lua"
local FIX_COLOR = Color3.fromRGB(10, 10, 10) -- 原本的黑底板

local Players = game:GetService("Players")
local player = Players.LocalPlayer

-- 记录加载前已有的界面，之后只认新出现的
local function snapshotGuis()
    local set = {}
    local pg = player:FindFirstChild("PlayerGui")
    if pg then
        for _, g in ipairs(pg:GetChildren()) do set[g] = true end
    end
    pcall(function()
        local cg = game:GetService("CoreGui")
        for _, g in ipairs(cg:GetChildren()) do set[g] = true end
    end)
    return set
end
local before = snapshotGuis()

-- 1) 原样加载原脚本
local ok, err = pcall(function()
    local src = game:HttpGet(ORIG_URL)
    loadstring(src)()
end)
if not ok then
    warn("[殺脚本修复] 原脚本加载失败：" .. tostring(err))
    return
end

-- 2) 等界面出现，找到左上角的白色底板改回黑色
task.spawn(function()
    local target
    for _ = 1, 60 do -- 最多等 30 秒
        local pools = {}
        local pg = player:FindFirstChild("PlayerGui")
        if pg then table.insert(pools, pg) end
        pcall(function()
            local cg = game:GetService("CoreGui")
            table.insert(pools, cg)
        end)

        for _, pool in ipairs(pools) do
            for _, gui in ipairs(pool:GetChildren()) do
                if not before[gui] and gui:IsA("ScreenGui") then
                    local best, bestScore
                    for _, d in ipairs(gui:GetDescendants()) do
                        local okCls = d:IsA("Frame") or d:IsA("ImageLabel") or d:IsA("ImageButton")
                        if okCls then
                            local okGeo, pos, size = pcall(function()
                                return d.AbsolutePosition, d.AbsoluteSize
                            end)
                            if okGeo and pos and size then
                                -- Logo 特征：左上角区域、近似方块、白色底
                                if size.X >= 20 and size.X <= 110
                                    and size.Y >= 20 and size.Y <= 110
                                    and math.abs(size.X - size.Y) <= 34
                                    and pos.X < 170 and pos.Y < 240 then
                                    local c = d.BackgroundColor3
                                    if c.R > 0.85 and c.G > 0.85 and c.B > 0.85 then
                                        local score = pos.X + pos.Y
                                        if not bestScore or score < bestScore then
                                            best, bestScore = d, score
                                        end
                                    end
                                end
                            end
                        end
                    end
                    if best then
                        target = best
                        break
                    end
                end
            end
            if target then break end
        end
        if target then break end
        task.wait(0.5)
    end

    if target then
        target.BackgroundColor3 = FIX_COLOR
        -- 底板再被改白就拉回来（只盯这一个元素，不碰别的）
        target.Changed:Connect(function(prop)
            if prop == "BackgroundColor3" and target.Parent then
                local c = target.BackgroundColor3
                if c.R > 0.85 and c.G > 0.85 and c.B > 0.85 then
                    target.BackgroundColor3 = FIX_COLOR
                end
            end
        end)
    end
end)
