# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

OptiKey is a WPF on-screen keyboard driven by eye trackers (also mouse, touch, gamepad), mainly for people with Motor Neuron Disease. .NET Framework 4.6, C#, Windows only. Licensed GPLv3; copyright is held by OPTIKEY LTD.

## Branches

**Work is on the 3.x line, not 4.x** (3.x supports Tobii consumer trackers such as Eye Tracker 5; 4.x removed them for licensing reasons).

- `main-v3` mirrors `upstream/v3-main` (3.2.5); keep it clean and update with `git merge --ff-only upstream/v3-main`.
- `prove-v3` is for local changes.
- `main` / `prove` are the 4.x line; its layout and build settings differ from what is described here.
- `origin` is the fork `rasciu/OptiKey`, `upstream` is `OptiKey/OptiKey`.

## Build and test

Old-style `.csproj` projects with `packages.config`: use Visual Studio's `msbuild`/`vstest.console`, not the `dotnet` CLI. Run from a Developer PowerShell. Solution platforms are `x86` and `Any CPU` (there is no `x64`).

```powershell
# Restore and build
msbuild OptiKey.sln /t:Restore /p:RestorePackagesConfig=true /p:Configuration=Debug /p:Platform=x86
msbuild OptiKey.sln /m /p:Configuration=Debug /p:Platform=x86

# All unit tests (NUnit 3 + Moq)
vstest.console src\JuliusSweetland.OptiKey.UnitTests\bin\Debug\JuliusSweetland.OptiKey.UnitTests.dll /TestAdapterPath:packages

# Single fixture or test
vstest.console src\JuliusSweetland.OptiKey.UnitTests\bin\Debug\JuliusSweetland.OptiKey.UnitTests.dll /TestAdapterPath:packages /TestCaseFilter:"FullyQualifiedName~<ClassOrMethodName>"
```

- Baseline on untouched 3.2.5: 200 of 201 tests pass; `ThenSelectionProgressShouldBeProcessed` (`WhenAttachServiceEventHandlers.cs`) fails.
- There is no lint step and no CI workflow on this line.
- `Directory.Build.targets` in the root is a local, uncommitted override that builds against .NET 4.6.2 when the 4.6 reference assemblies are missing.
- `OptiKeyDeployment.sln` adds the installer projects (Advanced Installer, `installer/`). `InstallerTranslations` regenerates `InstallerActions/InstallerStrings.cs`; don't commit that unintentionally.

## Architecture

### Four apps, one core

`JuliusSweetland.OptiKey.Core` is a class library (assembly name `OptiKey`) holding almost everything: services, view models, views, resources. `Pro`, `Chat`, `Mouse` and `Symbol` are thin executables.

- Each app's `App.xaml.cs` derives from `OptiKeyApp` (`Core/OptiKeyApp.cs`) and is the composition root: it constructs services by hand (no DI container). A change to service construction or startup order usually has to be repeated in all four.
- The input pipeline factory, calibration factory, validation and alerts live in `OptiKeyApp`.
- The apps link resources and `app.manifest` out of Core in their `.csproj`. A new keyboard XML, font, etc. must be added to every app project that should ship it.
- Projects list files explicitly: a new `.cs`, `.xaml` or resource needs a project entry or it is silently left out.

### Input to output pipeline (Rx)

1. Point source (`Observables/PointSources`, hardware adapters in `Services/PointSources`) emits gaze/mouse/touch positions.
2. Trigger sources (`Observables/TriggerSources`) turn them into selections (dwell, key/button, eye gestures), chosen from settings in `OptiKeyApp.CreateInputService`.
3. `InputService` (`InputService.subscriptions.cs`) publishes selection events.
4. `MainViewModel` handles them; key selection logic is in `MainViewModel.ServiceEventHandlers.cs`.
5. `KeyboardOutputService` / `MouseOutputService` act, using `PublishService` to send input to Windows.

Eye trackers implement `IPointService` (`Services/IPointService.cs`) and are selected by the `PointsSources` enum; Tobii gaze and calibration are in `TobiiEyeXPointService` / `TobiiEyeXCalibrationService` (SDK in `ext/TobiiEyeXSdk`). There is no runtime-loaded eye tracker DLL support.

### Keyboards and plugins

Built-in keyboards pair a view model (`UI/ViewModels/Keyboards`) with per-language XAML views (`UI/Views/Keyboards/<Language>`), mapped by `UI/Controls/KeyboardHost.cs`. Dynamic keyboards are user-editable XML (`Models/XmlKeyboardModels`), so schema changes must stay compatible with existing files. `StandardPlugins` are invoked from dynamic keyboards (metadata in `Models/PluginMetadata.cs`).

### Settings and localisation

- Settings are hand-written in `Core/Properties/Settings.cs`. Each app has a derived `Settings` that calls `InitialiseWithDerivedSettings`; Core reads `Settings.Default`. UI for them is in `UI/ViewModels/Management` and `UI/Views/Management`.
- UI strings are in `Core/Properties/Resources*.resx`; adding a language also touches `Enums/Languages.cs`, views and `KeyboardHost` (`docs/Localize.md`).

## Conventions

New source files start with:
`// Copyright (c) <year> OPTIKEY LTD (UK company number 11854839) - All Rights Reserved`

`app.manifest` has `uiAccess="false"` for development; `release.py` swaps in `app.manifest.deploy` for releases (`docs/UiAccess.md`). The version is updated with `update_version.py`.
