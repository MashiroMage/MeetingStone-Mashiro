BuildEnv(...)

local BrowsePanel = Addon:GetModule('BrowsePanel')
local BrowseFilter = Addon:GetModule('BrowseFilter')
local MainPanel = Addon:GetModule('MainPanel')
local Profile = Addon:GetModule('Profile')

-- 统一更新副本复选框的视觉状态（绿色高亮 / 灰白淡出）
local function updateDungeonBoxStyle(box, checked)
    local fs = box.Check:GetFontString()
    if checked then
        fs:SetTextColor(GREEN_FONT_COLOR.r, GREEN_FONT_COLOR.g, GREEN_FONT_COLOR.b, 1)
    else
        fs:SetTextColor(1, 1, 1, 0.5)
    end
end

-- 计算当前激活的过滤条件数量（用于在顶栏“过滤器”按钮显示徽标）
function BrowsePanel:GetActiveFilterCount()
    local activityItem = self.ActivityDropdown and self.ActivityDropdown:GetItem()
    local isMPlus = activityItem and activityItem.value == 'mplus'
    local count = 0

    if isMPlus then
        if MEETINGSTONE_UI_DB.DUNGEON_FILTER and next(MEETINGSTONE_UI_DB.DUNGEON_FILTER) then
            count = count + 1
        end
        if MEETINGSTONE_UI_DB.FILTER_TANK_STATE then count = count + 1 end
        if MEETINGSTONE_UI_DB.FILTER_HEALER_STATE then count = count + 1 end
        if MEETINGSTONE_UI_DB.FILTER_BLOODLUST_STATE then count = count + 1 end
        if MEETINGSTONE_UI_DB.FILTER_BREZ_STATE then count = count + 1 end
        if MEETINGSTONE_UI_DB.FILTER_DAMAGE_MPLUS then count = count + 1 end
        if MEETINGSTONE_UI_DB.FILTER_SAME_CLASS then count = count + 1 end
        if MEETINGSTONE_UI_DB.FILTER_HIDE_ONLY_NEED_BLOODLUST then count = count + 1 end
        if MEETINGSTONE_CHARACTER_DB.SPEC_FILTER and next(MEETINGSTONE_CHARACTER_DB.SPEC_FILTER) then
            count = count + 1
        end
    else
        if MEETINGSTONE_UI_DB.FILTER_TANK then count = count + 1 end
        if MEETINGSTONE_UI_DB.FILTER_HEALTH then count = count + 1 end
        if MEETINGSTONE_UI_DB.FILTER_DAMAGE then count = count + 1 end
    end

    return count
end

function BrowsePanel:UpdateFilterButtonBadge()
    if not self.ExSearchButton then
        return
    end
    local count = self:GetActiveFilterCount()
    if count > 0 then
        self.ExSearchButton:SetText(format('过滤器 |cff00ff00(%d)|r', count))
        self.ExSearchButton:SetTooltip('过滤器', format('当前已启用 %d 项过滤条件，点击展开/收起过滤面板', count))
    else
        self.ExSearchButton:SetText('过滤器')
        self.ExSearchButton:SetTooltip('过滤器', '点击展开/收起过滤面板')
    end
end

-- 过滤器按钮（顶栏）
function BrowsePanel:CreateSeasonFilter()
    if self.RefreshButton then
        self.RefreshButton:SetPoint('TOPRIGHT', MainPanel, 'TOPRIGHT', -180, -38)
    end
    if self.AdvButton then
        self.AdvButton:SetPoint('LEFT', self.RefreshButton, 'RIGHT', 80, 0)
    end

    local ExSearchButton = CreateFrame('Button', nil, self, 'UIMenuButtonStretchTemplate')

    local function onFilterButtonClick()
        local activityItem = self.ActivityDropdown:GetItem()
        if not activityItem then
            self.ExFilterPanel:SetShown(not self.ExFilterPanel:IsShown())
            return
        end
        if activityItem.value == 'mplus' then
            self.BlzFilterPanel:SetShown(not self.BlzFilterPanel:IsShown())
            self.ExFilterPanel:SetShown(false)
        else
            self.ExFilterPanel:SetShown(not self.ExFilterPanel:IsShown())
            self.BlzFilterPanel:SetShown(false)
        end
        self.AdvFilterPanel:SetShown(false)
    end

    do
        GUI:Embed(ExSearchButton, 'Tooltip')
        ExSearchButton:SetTooltipAnchor('ANCHOR_RIGHT')
        ExSearchButton:SetTooltip('过滤器', '点击展开/收起过滤面板')
        ExSearchButton:SetSize(83, 31)
        ExSearchButton:SetPoint('LEFT', self.RefreshButton, 'RIGHT', 0, 0)
        ExSearchButton:SetText('过滤器')
        ExSearchButton:SetNormalFontObject('GameFontNormal')
        ExSearchButton:SetHighlightFontObject('GameFontHighlight')
        ExSearchButton:SetDisabledFontObject('GameFontDisable')

        if Profile:IsProfileKeyNew('advShine', 60200.09) then
            local Shine = GUI:GetClass('ShineWidget'):New(ExSearchButton)
            do
                Shine:SetPoint('TOPLEFT', 5, -5)
                Shine:SetPoint('BOTTOMRIGHT', -5, 5)
            end
            ExSearchButton.Shine = Shine
            ExSearchButton:SetScript('OnClick', function()
                ExSearchButton:SetScript('OnClick', onFilterButtonClick)
                ExSearchButton:GetScript('OnClick')(ExSearchButton)
            end)
        else
            ExSearchButton:SetScript('OnClick', onFilterButtonClick)
        end
    end
    self.ExSearchButton = ExSearchButton
end

-- 地下城搜索面板（M+ 专用）
function BrowsePanel:CreateBlzFilterPanel()
    local Dungeons = BrowseFilter.Dungeons
    local containsValue = BrowseFilter.containsValue

    local BlzFilterPanel = CreateFrame('Frame', nil, self, 'SimplePanelTemplate')

    local closeButton = CreateFrame('Button', nil, BlzFilterPanel, 'UIPanelCloseButton')
    do
        closeButton:SetPoint('TOPRIGHT', 0, -1)
    end

    do
        GUI:Embed(BlzFilterPanel, 'Refresh')
        BlzFilterPanel:SetSize(480, 442 + #Dungeons * 15)
        BlzFilterPanel:SetPoint('TOPLEFT', MainPanel, 'TOPRIGHT', 2, -10)
        BlzFilterPanel:SetFrameLevel(self.ActivityList:GetFrameLevel() + 15)
        BlzFilterPanel:EnableMouse(true)
        local Label = BlzFilterPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
        do
            Label:SetPoint('TOP', 0, -10)
            Label:SetText('赛季地下城搜索')
        end
    end
    self.BlzFilterPanel = BlzFilterPanel
    BlzFilterPanel:SetShown(false)

    local enabled = C_LFGList.GetAdvancedFilter()
    -- 清除可能残留的服务器端职责过滤
    enabled.hasTank = false
    enabled.needsTank = false
    enabled.hasHealer = false
    enabled.needsHealer = false
    enabled.hasDamager = false
    enabled.needsDamager = false
    C_LFGList.SaveAdvancedFilter(enabled)
    self.MD = {}

    local dungeonBoxes = {}
    local roleUpdaters = {}

    local function saveAdvancedFilter()
        enabled.difficultyNormal = true
        enabled.difficultyHeroic = true
        enabled.difficultyMythic = true
        enabled.difficultyMythicPlus = true
        enabled.generalPlaystyle1 = true
        enabled.generalPlaystyle2 = true
        enabled.generalPlaystyle3 = true
        enabled.generalPlaystyle4 = true
        -- 清除服务器端职责过滤，改由本地过滤处理
        enabled.hasTank = false
        enabled.needsTank = false
        enabled.hasHealer = false
        enabled.needsHealer = false
        enabled.hasDamager = false
        enabled.needsDamager = false
        for i = #enabled.activities, 1, -1 do
            if not containsValue(Dungeons, enabled.activities[i]) then
                table.remove(enabled.activities, i)
            end
        end
        C_LFGList.SaveAdvancedFilter(enabled)
    end

    local function refreshListAndBadge()
        self:UpdateFilterButtonBadge()
        self.ActivityList:Refresh()
    end

    -- 左列标题区：副本过滤 + 一键清空
    local inset = BlzFilterPanel.Inset
    do
        local leftTitle = inset:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
        leftTitle:SetPoint('TOPLEFT', inset, 'TOPLEFT', 10, -8)
        leftTitle:SetText('副本过滤')
        leftTitle:SetTextColor(1, 0.82, 0)

        local clearDungeonsBtn = CreateFrame('Button', nil, inset)
        clearDungeonsBtn:SetSize(44, 16)
        clearDungeonsBtn:SetPoint('TOPRIGHT', inset, 'TOPLEFT', 196, -8)
        local clearDungeonsTxt = clearDungeonsBtn:CreateFontString(nil, 'ARTWORK', 'GameFontNormalSmall')
        clearDungeonsTxt:SetAllPoints()
        clearDungeonsTxt:SetText('清空')
        clearDungeonsTxt:SetTextColor(0.5, 0.8, 1)
        clearDungeonsBtn:SetScript('OnEnter', function() clearDungeonsTxt:SetTextColor(1, 1, 0.3) end)
        clearDungeonsBtn:SetScript('OnLeave', function() clearDungeonsTxt:SetTextColor(0.5, 0.8, 1) end)
        clearDungeonsBtn:SetScript('OnClick', function()
            wipe(MEETINGSTONE_UI_DB.DUNGEON_FILTER)
            for _, box in ipairs(dungeonBoxes) do
                box.Check:SetChecked(false)
                updateDungeonBoxStyle(box, false)
            end
            refreshListAndBadge()
        end)

        local leftSep = inset:CreateTexture(nil, 'ARTWORK')
        leftSep:SetColorTexture(0.5, 0.5, 0.5, 0.25)
        leftSep:SetHeight(1)
        leftSep:SetPoint('TOPLEFT', inset, 'TOPLEFT', 10, -28)
        leftSep:SetPoint('TOPRIGHT', inset, 'TOPLEFT', 196, -28)
    end

    local function createCheckBox(index, text, checked, value, cbEvent, cbFunc)
        local Box = Addon:GetClass('CheckBox'):New(inset)
        Box.Check:SetText(text or tostring(value))
        if index <= #Dungeons then
            updateDungeonBoxStyle(Box, checked)
        end
        Box.Check:SetChecked(checked)
        Box.dataValue = value
        Box:SetCallback(cbEvent, cbFunc)
        if index == 1 then
            Box:SetPoint('TOPLEFT', 10, -34)
            Box:SetPoint('TOPRIGHT', -10, -34)
        elseif index == #Dungeons + 1 then
            Box:SetPoint('TOPLEFT', self.MD[index - 1], 'BOTTOMLEFT', 0, -10)
            Box:SetPoint('TOPRIGHT', self.MD[index - 1], 'BOTTOMRIGHT', 0, -10)
        else
            Box:SetPoint('TOPLEFT', self.MD[index - 1], 'BOTTOMLEFT')
            Box:SetPoint('TOPRIGHT', self.MD[index - 1], 'BOTTOMRIGHT')
        end
        table.insert(self.MD, Box)
        return Box
    end

    local function createFilterBox(index, text, minVal, cbEvent, cbFunc)
        local Box = Addon:GetClass('FilterBox'):New(inset)
        Box.Check:SetText(text)
        Box.MinBox:SetMinMaxValues(0, 9999)
        Box.MinBox:SetText(minVal or 0)
        Box.MaxBox:SetText(9999)
        Box.MaxBox:SetMinMaxValues(9999, 9999)
        Box.Text:Hide()
        Box.MaxBox:Hide()
        Box:SetCallback(cbEvent, cbFunc)
        Box:SetPoint('TOPLEFT', self.MD[index - 1], 'BOTTOMLEFT', 0, -8)
        Box:SetPoint('TOPRIGHT', self.MD[index - 1], 'BOTTOMRIGHT', 0, -8)
        table.insert(self.MD, Box)
        return Box
    end

    for i, id in ipairs(Dungeons) do
        local name = C_LFGList.GetActivityGroupInfo(id)
        local checked = MEETINGSTONE_UI_DB.DUNGEON_FILTER[id] == true
        local box = createCheckBox(i, name, checked, id, 'OnChanged', function(b)
            local isChecked = b.Check:GetChecked()
            MEETINGSTONE_UI_DB.DUNGEON_FILTER[b.dataValue] = isChecked and true or nil
            updateDungeonBoxStyle(b, isChecked)
            refreshListAndBadge()
        end)
        dungeonBoxes[i] = box
    end

    -- 本地职责与功能性职业过滤
    local dpsBox, sameClassBox, blBox
    do
        local lastDungeon = self.MD[#self.MD]

        -- 互斥二选一行：[有XXX] [缺XXX]，点击已激活的按钮可取消
        local function createRolePair(hasText, needsText, dbKey, anchor, isFirst)
            local row = CreateFrame('Frame', nil, inset)
            row:SetHeight(22)
            row:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, isFirst and -10 or -4)
            row:SetPoint('TOPRIGHT', anchor, 'BOTTOMRIGHT', 0, isFirst and -10 or -4)

            local hasBtn = CreateFrame('Button', nil, row, 'UIPanelButtonTemplate')
            hasBtn:SetSize(88, 20)
            hasBtn:SetPoint('LEFT', 0, 0)
            hasBtn:SetText(hasText)

            local needsBtn = CreateFrame('Button', nil, row, 'UIPanelButtonTemplate')
            needsBtn:SetSize(88, 20)
            needsBtn:SetPoint('LEFT', hasBtn, 'RIGHT', 4, 0)
            needsBtn:SetText(needsText)

            local function updateState()
                local state = MEETINGSTONE_UI_DB[dbKey]
                hasBtn:GetFontString():SetTextColor(
                    state == 'has' and GREEN_FONT_COLOR.r or 1,
                    state == 'has' and GREEN_FONT_COLOR.g or 1,
                    state == 'has' and GREEN_FONT_COLOR.b or 1)
                needsBtn:GetFontString():SetTextColor(
                    1,
                    state == 'needs' and 0.5 or 1,
                    state == 'needs' and 0 or 1)
            end

            hasBtn:SetScript('OnClick', function()
                MEETINGSTONE_UI_DB[dbKey] = MEETINGSTONE_UI_DB[dbKey] == 'has' and nil or 'has'
                updateState()
                refreshListAndBadge()
            end)
            needsBtn:SetScript('OnClick', function()
                MEETINGSTONE_UI_DB[dbKey] = MEETINGSTONE_UI_DB[dbKey] == 'needs' and nil or 'needs'
                updateState()
                refreshListAndBadge()
            end)

            updateState()
            roleUpdaters[#roleUpdaters + 1] = updateState
            return row
        end

        local r1 = createRolePair('有坦克', '缺坦克', 'FILTER_TANK_STATE', lastDungeon, true)
        local r2 = createRolePair('有治疗', '缺治疗', 'FILTER_HEALER_STATE', r1)
        local r3 = createRolePair('有嗜血', '缺嗜血', 'FILTER_BLOODLUST_STATE', r2)
        local r4 = createRolePair('有战复', '缺战复', 'FILTER_BREZ_STATE', r3)

        local function createLocalToggle(text, dbKey, tooltip, anchor)
            if MEETINGSTONE_UI_DB[dbKey] == nil then
                MEETINGSTONE_UI_DB[dbKey] = false
            end
            local box = Addon:GetClass('CheckBox'):New(inset)
            box.Check:SetText(text)
            box.Check:SetChecked(MEETINGSTONE_UI_DB[dbKey])
            box:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, -4)
            box:SetPoint('TOPRIGHT', anchor, 'BOTTOMRIGHT', 0, -4)
            box:SetCallback('OnChanged', function()
                MEETINGSTONE_UI_DB[dbKey] = not MEETINGSTONE_UI_DB[dbKey]
                refreshListAndBadge()
            end)
            if tooltip then
                GUI:Embed(box.Check, 'Tooltip')
                box.Check:SetTooltip('说明', tooltip)
                box.Check:SetTooltipAnchor('ANCHOR_RIGHT')
            end
            table.insert(self.MD, box)
            return box
        end

        dpsBox       = createLocalToggle('缺输出', 'FILTER_DAMAGE_MPLUS', '仅显示输出位置未满的队伍', r4)
        sameClassBox = createLocalToggle('屏蔽同职业', 'FILTER_SAME_CLASS', '隐藏队内已有与你相同职业的队伍', dpsBox)
        blBox        = createLocalToggle('屏蔽只缺嗜血队伍', 'FILTER_HIDE_ONLY_NEED_BLOODLUST', '隐藏人数已达 4 人且队内无嗜血职业的队伍', sameClassBox)
    end

    local ratingBox = createFilterBox(#self.MD + 1, LFG_LIST_MINIMUM_RATING, enabled.minimumRating, 'OnChanged', function(box)
        enabled.minimumRating = box.MinBox:GetNumber()
    end)

    -- 底部操作按钮：[搜索更多队伍] [重置过滤]
    local SearchMoreButton = CreateFrame('Button', nil, BlzFilterPanel, 'UIPanelButtonTemplate')
    do
        SearchMoreButton:SetSize(130, 22)
        SearchMoreButton:SetPoint('BOTTOM', BlzFilterPanel, 'BOTTOM', -58, 3)
        SearchMoreButton:SetText('搜索更多队伍')
        SearchMoreButton:SetScript('OnClick', function(button)
            saveAdvancedFilter()
            for _, box in ipairs(dungeonBoxes) do
                local checked = MEETINGSTONE_UI_DB.DUNGEON_FILTER[box.dataValue] == true
                box.Check:SetChecked(checked)
                updateDungeonBoxStyle(box, checked)
            end
            button:Disable()
            self:DoSearch()
            C_Timer.After(3, function() button:Enable() end)
        end)
    end

    local ResetAllButton = CreateFrame('Button', nil, BlzFilterPanel, 'UIPanelButtonTemplate')
    do
        ResetAllButton:SetSize(100, 22)
        ResetAllButton:SetPoint('LEFT', SearchMoreButton, 'RIGHT', 8, 0)
        ResetAllButton:SetText('重置过滤')
        ResetAllButton:SetScript('OnClick', function()
            wipe(MEETINGSTONE_UI_DB.DUNGEON_FILTER)
            for _, box in ipairs(dungeonBoxes) do
                box.Check:SetChecked(false)
                updateDungeonBoxStyle(box, false)
            end

            MEETINGSTONE_UI_DB.FILTER_TANK_STATE = nil
            MEETINGSTONE_UI_DB.FILTER_HEALER_STATE = nil
            MEETINGSTONE_UI_DB.FILTER_BLOODLUST_STATE = nil
            MEETINGSTONE_UI_DB.FILTER_BREZ_STATE = nil
            for _, updateFn in ipairs(roleUpdaters) do
                updateFn()
            end

            MEETINGSTONE_UI_DB.FILTER_DAMAGE_MPLUS = false
            MEETINGSTONE_UI_DB.FILTER_SAME_CLASS = false
            MEETINGSTONE_UI_DB.FILTER_HIDE_ONLY_NEED_BLOODLUST = false
            dpsBox.Check:SetChecked(false)
            sameClassBox.Check:SetChecked(false)
            blBox.Check:SetChecked(false)

            enabled.minimumRating = 0
            ratingBox.MinBox:SetText(0)
            saveAdvancedFilter()

            if self.ResetClassSpecFilter then
                self:ResetClassSpecFilter(true)
            end

            refreshListAndBadge()
        end)
    end
end

-- 组队职责过滤面板（非 M+ 模式）
function BrowsePanel:CreateExSearchButton()
    local ExFilterPanel = CreateFrame('Frame', nil, self, 'SimplePanelTemplate')

    local closeButton = CreateFrame('Button', nil, ExFilterPanel, 'UIPanelCloseButton')
    do
        closeButton:SetPoint('TOPRIGHT', 0, -1)
    end

    do
        GUI:Embed(ExFilterPanel, 'Refresh')
        ExFilterPanel:SetSize(200, 120)
        ExFilterPanel:SetPoint('TOPLEFT', MainPanel, 'TOPRIGHT', 2, -10)
        ExFilterPanel:SetFrameLevel(self.ActivityList:GetFrameLevel() + 15)
        ExFilterPanel:EnableMouse(true)
        local Label = ExFilterPanel:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
        do
            Label:SetPoint('TOPLEFT', 15, -10)
            Label:SetText('组队过滤器')
        end
    end
    self.ExFilterPanel = ExFilterPanel
    ExFilterPanel:SetShown(false)

    local function createMemberFilter(text, DB_Name, tooltip, index)
        if MEETINGSTONE_UI_DB[DB_Name] == nil then
            MEETINGSTONE_UI_DB[DB_Name] = false
        end
        local Box = Addon:GetClass('CheckBox'):New(ExFilterPanel.Inset)
        Box.Check:SetText(text)
        Box.Check:SetChecked(MEETINGSTONE_UI_DB[DB_Name])
        Box:SetPoint('TOPLEFT', 10, 10 - 20 * index)
        Box:SetPoint('TOPRIGHT', -10, 10 - 20 * index)
        Box:SetCallback('OnChanged', function()
            MEETINGSTONE_UI_DB[DB_Name] = not MEETINGSTONE_UI_DB[DB_Name]
            self:UpdateFilterButtonBadge()
            self.ActivityList:Refresh()
        end)
        if tooltip then
            GUI:Embed(Box.Check, 'Tooltip')
            Box.Check:SetTooltip('说明', tooltip)
            Box.Check:SetTooltipAnchor('ANCHOR_BOTTOMRIGHT')
        end
    end

    createMemberFilter('坦克', 'FILTER_TANK', '隐藏已有坦克职业的队伍', 1)
    createMemberFilter('治疗', 'FILTER_HEALTH', '隐藏已有治疗职业的队伍', 2)
    createMemberFilter('输出', 'FILTER_DAMAGE', '隐藏输出职业满的队伍', 3)
end

-- 初始化所有扩展 UI（由 BrowseFilter:OnInitialize 调用）
function BrowsePanel:InitExtension()
    self:CreateSeasonFilter()
    self:CreateBlzFilterPanel()
    self:CreateExSearchButton()
    self:CreateClassSpecFilter()
    self:UpdateFilterButtonBadge()
end

-- 职业专精过滤面板（内嵌在 BlzFilterPanel 右侧列，M+ 专用）
-- 配置按角色保存在 MEETINGSTONE_CHARACTER_DB.SPEC_FILTER
function BrowsePanel:CreateClassSpecFilter()
    local BlzFilterPanel = self.BlzFilterPanel
    local ClassSpecData  = BrowseFilter.ClassSpecData
    local specFilter     = MEETINGSTONE_CHARACTER_DB.SPEC_FILTER
    local inset          = BlzFilterPanel.Inset

    -- 竖分割线
    local vSep = inset:CreateTexture(nil, 'ARTWORK')
    vSep:SetColorTexture(0.5, 0.5, 0.5, 0.35)
    vSep:SetWidth(1)
    vSep:SetPoint('TOP', inset, 'TOPLEFT', 203, -6)
    vSep:SetPoint('BOTTOM', inset, 'BOTTOMLEFT', 203, 30)

    -- 标题与全选按钮同一行，和左列“副本过滤 / 清空”水平对齐
    local title = inset:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
    title:SetPoint('TOPLEFT', inset, 'TOPLEFT', 211, -8)
    title:SetText('职业过滤器')
    title:SetTextColor(1, 0.82, 0)

    local allOnBtn = CreateFrame('Button', nil, inset)
    allOnBtn:SetSize(44, 16)
    allOnBtn:SetPoint('TOPRIGHT', inset, 'TOPRIGHT', -8, -8)
    local allOnTxt = allOnBtn:CreateFontString(nil, 'ARTWORK', 'GameFontNormalSmall')
    allOnTxt:SetAllPoints()
    allOnTxt:SetText('全选')
    allOnTxt:SetTextColor(0.5, 0.8, 1)
    allOnBtn:SetScript('OnEnter', function() allOnTxt:SetTextColor(1, 1, 0.3) end)
    allOnBtn:SetScript('OnLeave', function() allOnTxt:SetTextColor(0.5, 0.8, 1) end)

    -- 标题区底部细分隔线
    local hSep = inset:CreateTexture(nil, 'ARTWORK')
    hSep:SetColorTexture(0.5, 0.5, 0.5, 0.25)
    hSep:SetHeight(1)
    hSep:SetPoint('TOPLEFT', inset, 'TOPLEFT', 211, -28)
    hSep:SetPoint('TOPRIGHT', inset, 'TOPRIGHT', -8, -28)

    -- 布局常量
    local COL_X   = 211
    local ICON_W  = 24
    local NAME_W  = 72
    local SPEC_W  = 22
    local SPEC_G  = 4
    local ROW_H   = 30
    local ROW_Y0  = -34
    local SPEC_X0 = COL_X + ICON_W + 4 + NAME_W

    local specButtons = {}
    local classBtns   = {}

    for ci, classData in ipairs(ClassSpecData) do
        local rowY = ROW_Y0 - (ci - 1) * ROW_H

        -- 职业图标 CheckButton
        local classBtn = CreateFrame('CheckButton', nil, inset)
        classBtn:SetSize(ICON_W, ICON_W)
        classBtn:SetPoint('TOPLEFT', inset, 'TOPLEFT', COL_X, rowY)

        local classIconTex = classBtn:CreateTexture(nil, 'ARTWORK')
        classIconTex:SetAllPoints()
        classIconTex:SetTexture([[Interface\GLUES\CHARACTERCREATE\UI-CHARACTERCREATE-CLASSES]])
        if CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classData.file] then
            classIconTex:SetTexCoord(unpack(CLASS_ICON_TCOORDS[classData.file]))
        end

        local classDesatTex = classBtn:CreateTexture(nil, 'OVERLAY')
        classDesatTex:SetAllPoints()
        classDesatTex:SetColorTexture(0, 0, 0, 0.6)
        classDesatTex:Hide()
        classBtn.desatOverlay = classDesatTex

        classBtn:SetScript('OnEnter', function(self)
            GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
            GameTooltip:SetText(classData.name)
            GameTooltip:AddLine('点击批量切换该职业全部专精', 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        classBtn:SetScript('OnLeave', GameTooltip_Hide)

        -- 职业名标签（带职业颜色）
        local nameLabel = inset:CreateFontString(nil, 'ARTWORK', 'GameFontNormalSmall')
        nameLabel:SetSize(NAME_W, ROW_H)
        nameLabel:SetPoint('LEFT', classBtn, 'RIGHT', 4, 0)
        nameLabel:SetText(classData.name)
        nameLabel:SetJustifyH('LEFT')
        if RAID_CLASS_COLORS and RAID_CLASS_COLORS[classData.file] then
            local c = RAID_CLASS_COLORS[classData.file]
            nameLabel:SetTextColor(c.r, c.g, c.b)
        end

        -- 专精图标按钮
        local specBtns = {}
        for si, spec in ipairs(classData.specs) do
            local specBtn = CreateFrame('CheckButton', nil, inset)
            specBtn:SetSize(SPEC_W, SPEC_W)
            specBtn:SetPoint('TOPLEFT', inset, 'TOPLEFT',
                SPEC_X0 + (si - 1) * (SPEC_W + SPEC_G), rowY + 1)

            local specIconTex = specBtn:CreateTexture(nil, 'ARTWORK')
            specIconTex:SetPoint('TOPLEFT', 2, -2)
            specIconTex:SetPoint('BOTTOMRIGHT', -2, 2)
            specIconTex:SetTexture(spec.icon)

            local specDesatTex = specBtn:CreateTexture(nil, 'OVERLAY')
            specDesatTex:SetAllPoints()
            specDesatTex:SetColorTexture(0, 0, 0, 0.6)
            specDesatTex:Hide()
            specBtn.desatOverlay = specDesatTex

            local isEnabled = specFilter[spec.id] ~= false
            specBtn:SetChecked(isEnabled)
            if not isEnabled then specBtn.desatOverlay:Show() end

            local specID = spec.id
            specBtn:SetScript('OnEnter', function(self)
                GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
                GameTooltip:SetText(spec.name)
                GameTooltip:AddLine(specFilter[specID] == false and '|cffff5555已屏蔽|r（点击恢复显示）' or '|cff55ff55显示中|r（点击屏蔽该专精）', 0.8, 0.8, 0.8)
                GameTooltip:Show()
            end)
            specBtn:SetScript('OnLeave', GameTooltip_Hide)

            specBtn:SetScript('OnClick', function(self)
                local nowEnabled = (specFilter[specID] == false)
                if nowEnabled then specFilter[specID] = nil else specFilter[specID] = false end
                self:SetChecked(nowEnabled)
                self.desatOverlay:SetShown(not nowEnabled)

                local anyEnabled = false
                for _, sb in ipairs(specBtns) do
                    if sb:GetChecked() then anyEnabled = true; break end
                end
                classBtn:SetChecked(anyEnabled)
                classBtn.desatOverlay:SetShown(not anyEnabled)

                BrowsePanel:UpdateFilterButtonBadge()
                BrowsePanel.ActivityList:Refresh()
            end)

            specButtons[spec.id] = specBtn
            specBtns[#specBtns + 1] = specBtn
        end

        -- 初始化职业按钮状态
        local anyEnabled = false
        for _, sb in ipairs(specBtns) do
            if sb:GetChecked() then anyEnabled = true; break end
        end
        classBtn:SetChecked(anyEnabled)
        classBtn.desatOverlay:SetShown(not anyEnabled)

        -- 职业图标点击：批量切换该职业所有专精
        classBtn:SetScript('OnClick', function(self)
            local hasFiltered = false
            for _, spec in ipairs(classData.specs) do
                if specFilter[spec.id] == false then hasFiltered = true; break end
            end
            local nowEnabled = hasFiltered
            self:SetChecked(nowEnabled)
            self.desatOverlay:SetShown(not nowEnabled)
            for _, spec in ipairs(classData.specs) do
                if nowEnabled then specFilter[spec.id] = nil else specFilter[spec.id] = false end
                local sb = specButtons[spec.id]
                if sb then
                    sb:SetChecked(nowEnabled)
                    sb.desatOverlay:SetShown(not nowEnabled)
                end
            end
            BrowsePanel:UpdateFilterButtonBadge()
            BrowsePanel.ActivityList:Refresh()
        end)

        classBtns[ci] = { btn = classBtn, specBtns = specBtns, classData = classData }
    end

    function BrowsePanel:ResetClassSpecFilter(silent)
        for specID in pairs(specFilter) do
            specFilter[specID] = nil
        end
        for _, entry in ipairs(classBtns) do
            entry.btn:SetChecked(true)
            entry.btn.desatOverlay:Hide()
            for _, sb in ipairs(entry.specBtns) do
                sb:SetChecked(true)
                sb.desatOverlay:Hide()
            end
        end
        if not silent then
            BrowsePanel:UpdateFilterButtonBadge()
            BrowsePanel.ActivityList:Refresh()
        end
    end

    -- 全选：清除所有职业专精过滤
    allOnBtn:SetScript('OnClick', function()
        BrowsePanel:ResetClassSpecFilter(false)
    end)
end

-- 右键活动菜单
function BrowsePanel:ToggleActivityMenu(anchor, activity)
    local usable, reason = self:CheckSignUpStatus(activity)

    GUI:ToggleMenu(anchor, {
        {
            text = activity:GetName(), isTitle = true, notCheckable = true,
        },
        {
            text = '申请加入',
            func = function() self:SignUp(activity) end,
            disabled = not usable or activity:IsDelisted() or activity:IsApplication(),
            tooltipTitle = not (activity:IsDelisted() or activity:IsApplication()) and '申请加入',
            tooltipText = reason,
            tooltipWhileDisabled = true,
            tooltipOnButton = true,
        },
        {
            text = WHISPER_LEADER,
            func = function() ChatFrame_SendTell(activity:GetLeader()) end,
            disabled = not activity:GetLeader(),
            tooltipTitle = not activity:IsApplication() and WHISPER,
            tooltipText = not activity:IsApplication() and LFG_LIST_MUST_SIGN_UP_TO_WHISPER,
            tooltipOnButton = true,
            tooltipWhileDisabled = true,
        },
        {
            text = LFG_LIST_REPORT_GROUP_FOR,
            func = function()
                LFGList_ReportListing(activity:GetID(), activity:GetLeader())
                LFGListSearchPanel_UpdateResultList(LFGListFrame.SearchPanel)
            end,
        },
        {
            text = '屏蔽队长',
            func = function()
                local name = activity:GetLeader()
                if not name then return end
                BrowsePanel.IgnoreLeaderOnly[name] = true
                if MEETINGSTONE_UI_DB.IGNORE_TIPS_LOG then
                    print(name .. ' 已加入黑名单')
                end
                BrowsePanel.ActivityList:Refresh()
            end,
        },
        {
            text = '屏蔽同标题玩家',
            hidden = function() return not Profile:GetEnableIgnoreTitle() end,
            func = function()
                local title = activity:GetSummary()
                if not title then return end
                if MEETINGSTONE_UI_DB.IGNORE_TIPS_LOG then
                    print('添加过滤：', title)
                end
                BrowsePanel.IgnoreWithTitle[title] = true
                BrowsePanel.ActivityList:Refresh()
            end,
        },
        {
            text = '复制队长名字',
            func = function()
                local name = activity:GetLeader()
                if not name then return end
                print(name)
                GUI:CallUrlDialog(name)
            end,
        },
        { text = CANCEL },
    }, 'cursor')
end
