local httpService = game:GetService('HttpService')

local SaveManager = {} do
	SaveManager.Folder = 'LithiumSettings'
	SaveManager.Ignore = {}

	local function getToggles(self)
		return (self and self.Library and self.Library.Toggles) or rawget(_G, 'Toggles') or Toggles
	end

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

	SaveManager.Parser = {
		Toggle = {
			Save = function(idx, object)
				return { type = 'Toggle', idx = idx, value = object.Value }
			end,
			Load = function(idx, data, toggles)
				if toggles and toggles[idx] and toggles[idx].SetValue then
					pcall(function()
						toggles[idx]:SetValue(data.value)
					end)
				end
			end,
		},
		Slider = {
			Save = function(idx, object)
				return { type = 'Slider', idx = idx, value = tostring(object.Value) }
			end,
			Load = function(idx, data, _, options)
				if options and options[idx] and options[idx].SetValue then
					pcall(function()
						options[idx]:SetValue(data.value)
					end)
				end
			end,
		},
		Dropdown = {
			Save = function(idx, object)
				return { type = 'Dropdown', idx = idx, value = object.Value, mutli = object.Multi }
			end,
			Load = function(idx, data, _, options)
				if options and options[idx] and options[idx].SetValue then
					pcall(function()
						options[idx]:SetValue(data.value)
					end)
				end
			end,
		},
		ColorPicker = {
			Save = function(idx, object)
				local hex = type(object.Value) == 'string' and object.Value or object.Value:ToHex()
				return { type = 'ColorPicker', idx = idx, value = hex, transparency = object.Transparency }
			end,
			Load = function(idx, data, _, options)
				if options and options[idx] and options[idx].SetValueRGB then
					pcall(function()
						options[idx]:SetValueRGB(Color3.fromHex(data.value), data.transparency)
					end)
				end
			end,
		},
		KeyPicker = {
			Save = function(idx, object)
				return { type = 'KeyPicker', idx = idx, mode = object.Mode, key = object.Value }
			end,
			Load = function(idx, data, _, options)
				if options and options[idx] and options[idx].SetValue then
					pcall(function()
						options[idx]:SetValue({ data.key, data.mode })
					end)
				end
			end,
		},
		Input = {
			Save = function(idx, object)
				return { type = 'Input', idx = idx, text = object.Value }
			end,
			Load = function(idx, data, _, options)
				if options and options[idx] and type(data.text) == 'string' and options[idx].SetValue then
					pcall(function()
						options[idx]:SetValue(data.text)
					end)
				end
			end,
		},
	}

	function SaveManager:SetIgnoreIndexes(list)
		if type(list) ~= 'table' then return end
		for _, key in next, list do
			self.Ignore[key] = true
		end
	end

	function SaveManager:SetFolder(folder)
		self.Folder = folder
		self:BuildFolderTree()
	end

	function SaveManager:Save(name)
		if not name or tostring(name) == '' then
			return false, 'no config file is selected'
		end

		self:BuildFolderTree()
		local fullPath = self.Folder .. '/settings/' .. tostring(name) .. '.json'
		local data = { objects = {} }

		local toggles = getToggles(self)
		if type(toggles) == 'table' then
			for idx, toggle in next, toggles do
				if not self.Ignore[idx] and toggle and self.Parser[toggle.Type] then
					local ok, item = pcall(self.Parser[toggle.Type].Save, idx, toggle)
					if ok and item then
						table.insert(data.objects, item)
					end
				end
			end
		end

		local options = getOptions(self)
		if type(options) == 'table' then
			for idx, option in next, options do
				if not self.Ignore[idx] and option and self.Parser[option.Type] then
					local ok, item = pcall(self.Parser[option.Type].Save, idx, option)
					if ok and item then
						table.insert(data.objects, item)
					end
				end
			end
		end

		local success, encoded = pcall(httpService.JSONEncode, httpService, data)
		if not success then
			return false, 'failed to encode data'
		end

		local wrote = safeWriteFile(fullPath, encoded)
		if not wrote then
			return false, 'failed to write file'
		end
		return true
	end

	function SaveManager:Load(name)
		if not name or tostring(name) == '' then
			return false, 'no config file is selected'
		end

		local file = self.Folder .. '/settings/' .. tostring(name) .. '.json'
		if not safeIsFile(file) then
			return false, 'invalid file'
		end

		local raw = safeReadFile(file)
		if not raw then
			return false, 'read error'
		end

		local success, decoded = pcall(httpService.JSONDecode, httpService, raw)
		if not success or type(decoded) ~= 'table' or type(decoded.objects) ~= 'table' then
			return false, 'decode error'
		end

		local toggles = getToggles(self)
		local options = getOptions(self)

		for _, option in next, decoded.objects do
			local parser = option and self.Parser[option.type]
			if parser and parser.Load then
				task.spawn(function()
					parser.Load(option.idx, option, toggles, options)
				end)
			end
		end

		return true
	end

	function SaveManager:IgnoreThemeSettings()
		self:SetIgnoreIndexes({
			'BackgroundColor', 'MainColor', 'AccentColor', 'OutlineColor', 'FontColor',
			'ThemeManager_ThemeList', 'ThemeManager_CustomThemeList', 'ThemeManager_CustomThemeName',
		})
	end

	function SaveManager:BuildFolderTree()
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

	function SaveManager:RefreshConfigList()
		local list = safeListFiles(self.Folder .. '/settings')
		local out = {}

		for i = 1, #list do
			local file = tostring(list[i])
			if file:sub(-5) == '.json' then
				local pos = file:find('.json', 1, true)
				local start = pos
				local char = file:sub(pos, pos)
				while char ~= '/' and char ~= '\\' and char ~= '' and pos > 1 do
					pos = pos - 1
					char = file:sub(pos, pos)
				end

				if char == '/' or char == '\\' then
					table.insert(out, file:sub(pos + 1, start - 1))
				else
					table.insert(out, file:sub(1, start - 1))
				end
			end
		end

		return out
	end

	function SaveManager:SetLibrary(library)
		self.Library = library
	end

	function SaveManager:LoadAutoloadConfig()
		local autoPath = self.Folder .. '/settings/autoload.txt'
		if safeIsFile(autoPath) then
			local name = safeReadFile(autoPath)
			if not name or name:gsub('%s+', '') == '' then
				return
			end
			name = name:match('^%s*(.-)%s*$')
			local success, err = self:Load(name)
			if not success then
				notifySafe(self, 'Failed to load autoload config: ' .. tostring(err))
				return
			end
			notifySafe(self, string.format('Auto loaded config %q', name))
		end
	end

	local function resolveConfigSection(target)
		if type(target) == 'table' and type(target.AddInput) == 'function' and type(target.AddButton) == 'function' then
			return target
		end
		if type(target) == 'table' then
			if type(target.AddRightGroupbox) == 'function' then
				return target:AddRightGroupbox('Configuration')
			elseif type(target.AddMiddleGroupbox) == 'function' then
				return target:AddMiddleGroupbox('Configuration')
			elseif type(target.AddLeftGroupbox) == 'function' then
				return target:AddLeftGroupbox('Configuration')
			end
		end
		return target
	end

	function SaveManager:BuildConfigSection(target)
		assert(self.Library, 'Must set SaveManager.Library')
		local section = resolveConfigSection(target)
		local options = getOptions(self)

		if section.AddInput then
			section:AddInput('SaveManager_ConfigName', { Text = 'Config name', Default = '' })
		end
		if section.AddDropdown then
			section:AddDropdown('SaveManager_ConfigList', { Text = 'Config list', Values = self:RefreshConfigList(), AllowNull = true, Default = 1 })
		end
		if section.AddDivider then
			section:AddDivider()
		end

		if section.AddButton then
			section:AddButton('Create config', function()
				local nameObj = options and options.SaveManager_ConfigName
				local name = nameObj and tostring(nameObj.Value or '') or ''

				if name:gsub(' ', '') == '' then
					notifySafe(self, 'Invalid config name (empty)', 2)
					return
				end

				local success, err = self:Save(name)
				if not success then
					notifySafe(self, 'Failed to save config: ' .. tostring(err))
					return
				end

				notifySafe(self, string.format('Created config %q', name))
				local listObj = options and options.SaveManager_ConfigList
				if listObj and listObj.SetValues then
					pcall(function()
						listObj:SetValues(self:RefreshConfigList())
						if listObj.SetValue then
							listObj:SetValue(nil)
						end
					end)
				end
			end)

			section:AddButton('Load config', function()
				local listObj = options and options.SaveManager_ConfigList
				local name = listObj and listObj.Value
				local success, err = self:Load(name)
				if not success then
					notifySafe(self, 'Failed to load config: ' .. tostring(err))
					return
				end
				notifySafe(self, string.format('Loaded config %q', tostring(name)))
			end)

			section:AddButton('Overwrite config', function()
				local listObj = options and options.SaveManager_ConfigList
				local name = listObj and listObj.Value
				local success, err = self:Save(name)
				if not success then
					notifySafe(self, 'Failed to overwrite config: ' .. tostring(err))
					return
				end
				notifySafe(self, string.format('Overwrote config %q', tostring(name)))
			end)

			section:AddButton('Refresh list', function()
				local listObj = options and options.SaveManager_ConfigList
				if listObj and listObj.SetValues then
					pcall(function()
						listObj:SetValues(self:RefreshConfigList())
						if listObj.SetValue then
							listObj:SetValue(nil)
						end
					end)
				end
			end)

			section:AddButton('Set as autoload', function()
				local listObj = options and options.SaveManager_ConfigList
				local name = listObj and listObj.Value
				if not name or tostring(name) == '' then
					notifySafe(self, 'Select a config first', 2)
					return
				end
				safeWriteFile(self.Folder .. '/settings/autoload.txt', tostring(name))
				if SaveManager.AutoloadLabel and SaveManager.AutoloadLabel.SetText then
					pcall(function()
						SaveManager.AutoloadLabel:SetText('Current autoload config: ' .. tostring(name))
					end)
				end
				notifySafe(self, string.format('Set %q to auto load', tostring(name)))
			end)
		end

		if section.AddLabel then
			SaveManager.AutoloadLabel = section:AddLabel('Current autoload config: none', true)
			local autoPath = self.Folder .. '/settings/autoload.txt'
			if safeIsFile(autoPath) then
				local name = safeReadFile(autoPath)
				if name and name:gsub('%s+', '') ~= '' and SaveManager.AutoloadLabel and SaveManager.AutoloadLabel.SetText then
					pcall(function()
						SaveManager.AutoloadLabel:SetText('Current autoload config: ' .. name:match('^%s*(.-)%s*$'))
					end)
				end
			end
		end

		self:SetIgnoreIndexes({ 'SaveManager_ConfigList', 'SaveManager_ConfigName' })
	end

	SaveManager:BuildFolderTree()
end

return SaveManager
