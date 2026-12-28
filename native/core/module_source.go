package core

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
)

func validModuleEditID(id string) bool {
	return moduleIDPattern.MatchString(id)
}

func (engine *nativeEngine) moduleSource(id string) (map[string]any, error) {
	if !validModuleEditID(id) {
		return nil, errors.New("模块标识无效")
	}
	data, err := os.ReadFile(filepath.Join(engine.downloader.moduleRoot(), id, moduleEntry))
	if err != nil {
		return nil, err
	}
	if len(data) > moduleEntryBytes {
		return nil, fmt.Errorf("模块代码超过 %d MB", moduleEntryBytes>>20)
	}
	return map[string]any{"code": string(data)}, nil
}

func (engine *nativeEngine) saveModuleSource(id, code string) (map[string]any, error) {
	if !validModuleEditID(id) {
		return nil, errors.New("模块标识无效")
	}
	if len(code) > moduleEntryBytes {
		return nil, fmt.Errorf("模块代码超过 %d MB", moduleEntryBytes>>20)
	}
	root := filepath.Join(engine.downloader.moduleRoot(), id)
	manifest, err := os.ReadFile(filepath.Join(root, moduleManifest))
	if err != nil {
		return nil, err
	}
	if _, _, err := parseModuleManifest(manifest); err != nil {
		return nil, err
	}
	if _, err := parseModule(manifest, []byte(code)); err != nil {
		return nil, fmt.Errorf("代码语法错误：%w", err)
	}
	loadedModules.Lock()
	defer loadedModules.Unlock()
	target := filepath.Join(root, moduleEntry)
	temp := target + ".saving"
	if err := os.WriteFile(temp, []byte(code), 0o600); err != nil {
		return nil, err
	}
	if err := os.Rename(temp, target); err != nil {
		_ = os.Remove(temp)
		return nil, err
	}
	if err := engine.downloader.reloadModuleLocked(id); err != nil {
		return nil, fmt.Errorf("代码已写入，但重新加载失败：%w", err)
	}
	if !registeredProviderSource(id) {
		return nil, errors.New("代码已写入，但模块未能加载")
	}
	return map[string]any{"sources": engine.sourceList()}, nil
}
