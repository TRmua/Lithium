local httpService = game:GetService('HttpService')

local ThemeManager = {} do
	ThemeManager.Folder = 'LithiumSettings'
	ThemeManager.Library = nil

	local function getOptions(self)
		return (self and self.Library and self.Library.Options) or rawget(_G, 'Options') or Options
	end

	local function notifySafe(self, text, time)
		pcall(function()
			if self and self.Library and self.Library.Notify then
				self.Library:Notify(text, time)
			end
		end)
	end

	local function safeIsFile(path)
		local ok, res = pcall(isfile, path)
		return ok and res == true
	end

	local function safeIsFolder(path)
		local ok, res = pcall(isfolder, path)
		return ok and res == true
	end

	local function safeMakeFolder(path)
		pcall(makefolder, path)
	end

	local function safeReadFile(path)
		local ok, res = pcall(readfile, path)
		return ok and res or nil
	end

	local function safeWriteFile(path, content)
		return pcall(writefile, path, content)
	end

	local function safeListFiles(path)
		local ok, res = pcall(listfiles, path)
		return (ok and type(res) == 'table') and res or {}
	end

	ThemeManager.BuiltInThemes = {
		['Default']     = { 1, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"1c1c1c","AccentColor":"0055ff","BackgroundColor":"141414","OutlineColor":"323232"}') },
		['BBot']        = { 2, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"1e1e1e","AccentColor":"7e48a3","BackgroundColor":"232323","OutlineColor":"141414"}') },
		['Fatality']    = { 3, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"1e1842","AccentColor":"c50754","BackgroundColor":"191335","OutlineColor":"3c355d"}') },
		['Jester']      = { 4, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"242424","AccentColor":"db4467","BackgroundColor":"1c1c1c","OutlineColor":"373737"}') },
		['Mint']        = { 5, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"242424","AccentColor":"3db488","BackgroundColor":"1c1c1c","OutlineColor":"373737"}') },
		['Tokyo Night'] = { 6, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"191925","AccentColor":"6759b3","BackgroundColor":"16161f","OutlineColor":"323232"}') },
		['Ubuntu']      = { 7, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"3e3e3e","AccentColor":"e2581e","BackgroundColor":"323232","OutlineColor":"191919"}') },
		['Quartz']      = { 8, httpService:JSONDecode('{"FontColor":"ffffff","MainColor":"232330","AccentColor":"426e87","BackgroundColor":"1d1b26","OutlineColor":"27232f"}') },
	}

	function ThemeManager:ApplyTheme(theme)
		if not theme then return end
		local customThemeData = self:GetCustomTheme(theme)
		local data = customThemeData or self.BuiltInThemes[theme]
		if not data or not self.Library then return end

		local options = getOptions(self)
		local scheme = customThemeData or data[2]
		for idx, col in next, scheme do
			local ok, color3 = pcall(Color3.fromHex, col)
			if ok and color3 then
				self.Library[idx] = color3
				if options and options[idx] and options[idx].SetValueRGB then
					pcall(function()
						options[idx]:SetValueRGB(color3)
					end)
				end
			end
		end

		self:ThemeUpdate()
	end

	function ThemeManager:ThemeUpdate()
		if not self.Library then return end
		local options = getOptions(self)
		local fields = { 'FontColor', 'MainColor', 'AccentColor', 'BackgroundColor', 'OutlineColor' }
		for _, field in next, fields do
			if options and options[field] and options[field].Value ~= nil then
				self.Library[field] = options[field].Value
			end
		end

		pcall(function()
			if self.Library.GetDarkerColor and self.Library.AccentColor then
				self.Library.AccentColorDark = self.Library:GetDarkerColor(self.Library.AccentColor)
			end
			if self.Library.UpdateColorsUsingRegistry then
				self.Library:UpdateColorsUsingRegistry()
			end
		end)
	end

	function ThemeManager:LoadDefault()
		local theme = 'Default'
		local defaultPath = self.Folder .. '/themes/default.txt'
		local content = safeIsFile(defaultPath) and safeReadFile(defaultPath)
		local isDefault = true

		if content and content:gsub('%s+', '') ~= '' then
			content = content:match('^%s*(.-)%s*$')
			if self.BuiltInThemes[content] then
				theme = content
			elseif self:GetCustomTheme(content) then
				theme = content
				isDefault = false
			end
		elseif self.DefaultTheme and self.BuiltInThemes[self.DefaultTheme] then
			theme = self.DefaultTheme
		end

		local options = getOptions(self)
		if isDefault and options and options.ThemeManager_ThemeList and options.ThemeManager_ThemeList.SetValue then
			pcall(function()
				options.ThemeManager_ThemeList:SetValue(theme)
			end)
		else
			self:ApplyTheme(theme)
		end
	end

	function ThemeManager:SaveDefault(theme)
		if not theme or tostring(theme) == '' then return end
		self:BuildFolderTree()
		safeWriteFile(self.Folder .. '/themes/default.txt', tostring(theme))
	end

	function ThemeManager:CreateThemeManager(groupbox)
		if not groupbox then return end
		local options = getOptions(self)

		if groupbox.AddLabel then
			groupbox:AddLabel('Background color'):AddColorPicker('BackgroundColor', { Default = self.Library.BackgroundColor })
			groupbox:AddLabel('Main color'):AddColorPicker('MainColor', { Default = self.Library.MainColor })
			groupbox:AddLabel('Accent color'):AddColorPicker('AccentColor', { Default = self.Library.AccentColor })
			groupbox:AddLabel('Outline color'):AddColorPicker('OutlineColor', { Default = self.Library.OutlineColor })
			groupbox:AddLabel('Font color'):AddColorPicker('FontColor', { Default = self.Library.FontColor })
		end

		local ThemesArray = {}
		for Name in next, self.BuiltInThemes do
			table.insert(ThemesArray, Name)
		end
		table.sort(ThemesArray, function(a, b)
			return self.BuiltInThemes[a][1] < self.BuiltInThemes[b][1]
		end)

		if groupbox.AddDivider then
			groupbox:AddDivider()
		end
		if groupbox.AddDropdown then
			groupbox:AddDropdown('ThemeManager_ThemeList', { Text = 'Theme list', Values = ThemesArray, Default = 1 })
		end

		if groupbox.AddButton then
			groupbox:AddButton('Set as default', function()
				local opts = getOptions(self)
				local chosen = opts and opts.ThemeManager_ThemeList and opts.ThemeManager_ThemeList.Value
				if chosen then
					self:SaveDefault(chosen)
					notifySafe(self, string.format('Set default theme to %q', tostring(chosen)))
				end
			end)
		end

		if options and options.ThemeManager_ThemeList and options.ThemeManager_ThemeList.OnChanged then
			options.ThemeManager_ThemeList:OnChanged(function()
				local opts = getOptions(self)
				self:ApplyTheme(opts.ThemeManager_ThemeList.Value)
			end)
		end

		if groupbox.AddDivider then
			groupbox:AddDivider()
		end
		if groupbox.AddInput then
			groupbox:AddInput('ThemeManager_CustomThemeName', { Text = 'Custom theme name', Default = '' })
		end
		if groupbox.AddDropdown then
			groupbox:AddDropdown('ThemeManager_CustomThemeList', { Text = 'Custom themes', Values = self:ReloadCustomThemes(), AllowNull = true, Default = 1 })
		end
		if groupbox.AddDivider then
			groupbox:AddDivider()
		end

		if groupbox.AddButton then
			groupbox:AddButton('Save theme', function()
				local opts = getOptions(self)
				local name = opts and opts.ThemeManager_CustomThemeName and tostring(opts.ThemeManager_CustomThemeName.Value or '') or ''
				self:SaveCustomTheme(name)
				if opts and opts.ThemeManager_CustomThemeList and opts.ThemeManager_CustomThemeList.SetValues then
					pcall(function()
						opts.ThemeManager_CustomThemeList:SetValues(self:ReloadCustomThemes())
						if opts.ThemeManager_CustomThemeList.SetValue then
							opts.ThemeManager_CustomThemeList:SetValue(nil)
						end
					end)
				end
			end)

			groupbox:AddButton('Load theme', function()
				local opts = getOptions(self)
				local chosen = opts and opts.ThemeManager_CustomThemeList and opts.ThemeManager_CustomThemeList.Value
				if chosen then
					self:ApplyTheme(chosen)
				end
			end)

			groupbox:AddButton('Refresh list', function()
				local opts = getOptions(self)
				if opts and opts.ThemeManager_CustomThemeList and opts.ThemeManager_CustomThemeList.SetValues then
					pcall(function()
						opts.ThemeManager_CustomThemeList:SetValues(self:ReloadCustomThemes())
						if opts.ThemeManager_CustomThemeList.SetValue then
							opts.ThemeManager_CustomThemeList:SetValue(nil)
						end
					end)
				end
			end)

			groupbox:AddButton('Set as default', function()
				local opts = getOptions(self)
				local chosen = opts and opts.ThemeManager_CustomThemeList and opts.ThemeManager_CustomThemeList.Value
				if chosen ~= nil and tostring(chosen) ~= '' then
					self:SaveDefault(chosen)
					notifySafe(self, string.format('Set default theme to %q', tostring(chosen)))
				end
			end)
		end

		self:LoadDefault()

		local function UpdateTheme()
			self:ThemeUpdate()
		end

		local opts = getOptions(self)
		if opts then
			for _, field in next, { 'BackgroundColor', 'MainColor', 'AccentColor', 'OutlineColor', 'FontColor' } do
				if opts[field] and opts[field].OnChanged then
					opts[field]:OnChanged(UpdateTheme)
				end
			end
		end
	end

	function ThemeManager:GetCustomTheme(file)
		if not file or tostring(file) == '' then return nil end
		local fname = tostring(file)
		if fname:sub(-5) ~= '.json' then
			fname = fname .. '.json'
		end
		local path = self.Folder .. '/themes/' .. fname
		if not safeIsFile(path) then
			return nil
		end

		local data = safeReadFile(path)
		if not data then return nil end

		local success, decoded = pcall(httpService.JSONDecode, httpService, data)
		return (success and type(decoded) == 'table') and decoded or nil
	end

	function ThemeManager:SaveCustomTheme(file)
		if not file or tostring(file):gsub(' ', '') == '' then
			notifySafe(self, 'Invalid file name for theme (empty)', 3)
			return
		end

		self:BuildFolderTree()
		local opts = getOptions(self)
		local theme = {}
		local fields = { 'FontColor', 'MainColor', 'AccentColor', 'BackgroundColor', 'OutlineColor' }

		for _, field in next, fields do
			local opt = opts and opts[field]
			if opt and opt.Value ~= nil then
				theme[field] = type(opt.Value) == 'string' and opt.Value or opt.Value:ToHex()
			end
		end

		safeWriteFile(self.Folder .. '/themes/' .. tostring(file) .. '.json', httpService:JSONEncode(theme))
	end

	function ThemeManager:ReloadCustomThemes()
		local list = safeListFiles(self.Folder .. '/themes')
		local out = {}

		for i = 1, #list do
			local file = tostring(list[i])
			if file:sub(-5) == '.json' then
				local pos = file:find('.json', 1, true)
				local char = file:sub(pos, pos)
				while char ~= '/' and char ~= '\\' and char ~= '' and pos > 1 do
					pos = pos - 1
					char = file:sub(pos, pos)
				end

				if char == '/' or char == '\\' then
					table.insert(out, file:sub(pos + 1))
				else
					table.insert(out, file)
				end
			end
		end

		return out
	end

	function ThemeManager:SetLibrary(lib)
		self.Library = lib
	end

	function ThemeManager:BuildFolderTree()
		local paths = {}
		local parts = tostring(self.Folder):split('/')
		for idx = 1, #parts do
			paths[#paths + 1] = table.concat(parts, '/', 1, idx)
		end

		table.insert(paths, self.Folder .. '/themes')
		table.insert(paths, self.Folder .. '/settings')

		for i = 1, #paths do
			local str = paths[i]
			if not safeIsFolder(str) then
				safeMakeFolder(str)
			end
		end
	end

	function ThemeManager:SetFolder(folder)
		self.Folder = folder
		self:BuildFolderTree()
	end

	function ThemeManager:CreateGroupBox(tab)
		assert(self.Library, 'Must set ThemeManager.Library first!')
		if type(tab) == 'table' then
			if type(tab.AddLeftGroupbox) == 'function' then
				return tab:AddLeftGroupbox('Themes')
			elseif type(tab.AddMiddleGroupbox) == 'function' then
				return tab:AddMiddleGroupbox('Themes')
			elseif type(tab.AddRightGroupbox) == 'function' then
				return tab:AddRightGroupbox('Themes')
			end
		end
		return tab
	end

	function ThemeManager:ApplyToTab(tab)
		assert(self.Library, 'Must set ThemeManager.Library first!')
		local groupbox = self:CreateGroupBox(tab)
		self:CreateThemeManager(groupbox)
	end

	function ThemeManager:ApplyToGroupbox(groupbox)
		assert(self.Library, 'Must set ThemeManager.Library first!')
		self:CreateThemeManager(groupbox)
	end

	ThemeManager:BuildFolderTree()
end

return ThemeManager
