# VPX excluded components

Never import these. A new session must not propose them again without a new, documented licence check (rule 7
of the memory rules). Generated on 2026-11-26 from the local VPX 10.9.0 snapshot: C++ files of `src/` whose first
line is **not** `// license:GPLv3+` (old MAME-like licence: no commercial use).

## Also excluded
- `src/assets/` sample tables (blank, stripped, example, light sequence): no written licence, manufacturers' names, sounds of unknown origin.
- `third-party/`: other licences, not needed (see `../licensing/DEPENDENCY_LICENSES.md`).
- Any table, ROM, artwork, logo, trademark or sound made by others.

## Files (category C, 112 files)
```
src/core/generated/vpinball_standalone_i.h
src/core/generated/vpinball_standalone_i_proxy.cpp
src/core/git_version.h
src/core/Scriptable.cpp
src/core/Scriptable.h
src/core/ScriptInterpreter.cpp
src/core/ScriptInterpreter.h
src/core/vpversion.h
src/input/PlungerHandler.h
src/input/PlungerKalmanFilter.h
src/math/ExponentialMovingAverage.h
src/parts/Collection.cpp
src/parts/Collection.h
src/physics/cabinet/MotionGainCalibratorAxis.h
src/physics/cabinet/NudgeHandler.h
src/renderer/AreaTex.h
src/renderer/SearchTex.h
src/ui/live/editor/EditorTheme.h
src/ui/live/editor/parts/BallUIPart.cpp
src/ui/live/editor/parts/BallUIPart.h
src/ui/live/editor/parts/BumperUIPart.cpp
src/ui/live/editor/parts/BumperUIPart.h
src/ui/live/editor/parts/DecalUIPart.cpp
src/ui/live/editor/parts/DecalUIPart.h
src/ui/live/editor/parts/DispReelUIPart.cpp
src/ui/live/editor/parts/DispReelUIPart.h
src/ui/live/editor/parts/EditorUIPart.cpp
src/ui/live/editor/parts/EditorUIPart.h
src/ui/live/editor/parts/EditorUIPartRegistry.cpp
src/ui/live/editor/parts/EditorUIPartRegistry.h
src/ui/live/editor/parts/FlasherUIPart.cpp
src/ui/live/editor/parts/FlasherUIPart.h
src/ui/live/editor/parts/FlipperUIPart.cpp
src/ui/live/editor/parts/FlipperUIPart.h
src/ui/live/editor/parts/GateUIPart.cpp
src/ui/live/editor/parts/GateUIPart.h
src/ui/live/editor/parts/HitTargetUIPart.cpp
src/ui/live/editor/parts/HitTargetUIPart.h
src/ui/live/editor/parts/KickerUIPart.cpp
src/ui/live/editor/parts/KickerUIPart.h
src/ui/live/editor/parts/LightSeqUIPart.cpp
src/ui/live/editor/parts/LightSeqUIPart.h
src/ui/live/editor/parts/LightUIPart.cpp
src/ui/live/editor/parts/LightUIPart.h
src/ui/live/editor/parts/PartGroupUIPart.cpp
src/ui/live/editor/parts/PartGroupUIPart.h
src/ui/live/editor/parts/PlungerUIPart.cpp
src/ui/live/editor/parts/PlungerUIPart.h
src/ui/live/editor/parts/PrimitiveUIPart.cpp
src/ui/live/editor/parts/PrimitiveUIPart.h
src/ui/live/editor/parts/RampUIPart.cpp
src/ui/live/editor/parts/RampUIPart.h
src/ui/live/editor/parts/RubberUIPart.cpp
src/ui/live/editor/parts/RubberUIPart.h
src/ui/live/editor/parts/SpinnerUIPart.cpp
src/ui/live/editor/parts/SpinnerUIPart.h
src/ui/live/editor/parts/SurfaceUIPart.cpp
src/ui/live/editor/parts/SurfaceUIPart.h
src/ui/live/editor/parts/TextBoxUIPart.cpp
src/ui/live/editor/parts/TextBoxUIPart.h
src/ui/live/editor/parts/TimerUIPart.cpp
src/ui/live/editor/parts/TimerUIPart.h
src/ui/live/editor/parts/TriggerUIPart.cpp
src/ui/live/editor/parts/TriggerUIPart.h
src/ui/live/editor/PropertyPane.cpp
src/ui/live/editor/PropertyPane.h
src/ui/live/IconsLucide.h
src/ui/live/ImGuiHelpers.h
src/ui/live/LucideFont.h
src/ui/win/codeview.cpp
src/ui/win/codeview.h
src/ui/win/IWinUIPart.h
src/ui/win/parts/BallWinUIPart.h
src/ui/win/parts/BumperWinUIPart.h
src/ui/win/parts/DecalWinUIPart.h
src/ui/win/parts/DispReelWinUIPart.h
src/ui/win/parts/DragPointWinUIPart.h
src/ui/win/parts/FlasherWinUIPart.h
src/ui/win/parts/FlipperWinUIPart.h
src/ui/win/parts/GateWinUIPart.h
src/ui/win/parts/HitTargetWinUIPart.h
src/ui/win/parts/KickerWinUIPart.h
src/ui/win/parts/LightCenterWinUIPart.h
src/ui/win/parts/LightSeqWinUIPart.h
src/ui/win/parts/LightWinUIPart.h
src/ui/win/parts/PartGroupWinUIPart.h
src/ui/win/parts/PlungerWinUIPart.h
src/ui/win/parts/PrimitiveWinUIPart.h
src/ui/win/parts/RampWinUIPart.h
src/ui/win/parts/RubberWinUIPart.h
src/ui/win/parts/SpinnerWinUIPart.h
src/ui/win/parts/SurfaceWinUIPart.h
src/ui/win/parts/TableWinUIPart.h
src/ui/win/parts/TextboxWinUIPart.h
src/ui/win/parts/TimerWinUIPart.h
src/ui/win/parts/TriggerWinUIPart.h
src/ui/win/resource.h
src/ui/win/WinUIPartRegistry.h
src/utils/BlackBox.cpp
src/utils/BlackBox.h
src/utils/CrashHandler.cpp
src/utils/CrashHandler.h
src/utils/eventproxy.h
src/utils/hash.h
src/utils/lzwreader.cpp
src/utils/lzwreader.h
src/utils/MemoryStatus.cpp
src/utils/MemoryStatus.h
src/utils/StackTrace.cpp
src/utils/StackTrace.h
src/utils/ushock_output.cpp
src/utils/ushock_output.h
```
