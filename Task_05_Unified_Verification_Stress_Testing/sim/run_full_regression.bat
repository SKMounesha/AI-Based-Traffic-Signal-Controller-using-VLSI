@echo off
setlocal enabledelayedexpansion

REM ============================================================================
REM AMTGC - Unified Full Regression Runner (Reorganized Task_01..Task_06 Layout)
REM Runs all 9 testbenches with Icarus Verilog (-g2001 -Wall).
REM Usage: Task_05_Unified_Verification_Stress_Testing\sim\run_full_regression.bat
REM ============================================================================

pushd "%~dp0..\.."
set "IVERILOG=C:\iverilog\bin\iverilog.exe"
set "VVP=C:\iverilog\bin\vvp.exe"
set "PATH=C:\iverilog\bin;%PATH%"

if not exist "%IVERILOG%" (
    echo [ERROR] Icarus Verilog not found at %IVERILOG%
    popd
    exit /b 1
)

if not exist "sim\waveforms" mkdir "sim\waveforms"

set "SH=shared\rtl"
set "T2R=Task_02_Parameterized_RTL_Design\rtl"
set "T2T=Task_02_Parameterized_RTL_Design\tb"
set "T3R=Task_03_System_Integration\rtl"
set "T3T=Task_03_System_Integration\tb"
set "T4R=Task_04_Traffic_Adaptive_Timing\rtl"
set "T4T=Task_04_Traffic_Adaptive_Timing\tb"
set "T5T=Task_05_Unified_Verification_Stress_Testing\tb"

set /a TB_PASS=0
set /a TB_FAIL=0

echo ============================================================================
echo  AMTGC UNIFIED REGRESSION SUITE (Task-Wise Layout, -g2001 -Wall)
echo ============================================================================

call :RUN_TB "tb_generic_timer" "sim\timer_test.vvp" "%SH%\generic_timer.v %T2T%\tb_generic_timer.v"
call :RUN_TB "tb_junction_controller" "sim\junction_test.vvp" "%SH%\generic_timer.v %T2R%\junction_controller.v %T2T%\tb_junction_controller.v"
call :RUN_TB "tb_ped_arbiter" "sim\ped_arbiter_test.vvp" "%T3R%\ped_arbiter.v %T3T%\tb_ped_arbiter.v"
call :RUN_TB "tb_green_wave_coordinator" "sim\green_wave_test.vvp" "%SH%\generic_timer.v %T3R%\green_wave_coordinator.v %T3T%\tb_green_wave_coordinator.v"
call :RUN_TB "tb_amtgc_top" "sim\amtgc_top_test.vvp" "%SH%\generic_timer.v %T2R%\junction_controller.v %T3R%\ped_arbiter.v %T3R%\green_wave_coordinator.v %T3R%\amtgc_top.v %T3T%\tb_amtgc_top.v"
call :RUN_TB "tb_traffic_density" "sim\traffic_density_test.vvp" "%T4R%\traffic_density.v %T4T%\tb_traffic_density.v"
call :RUN_TB "tb_adaptive_timing_controller" "sim\adaptive_timing_test.vvp" "%T4R%\adaptive_timing_controller.v %T4T%\tb_adaptive_timing_controller.v"
call :RUN_TB "tb_amtgc_adaptive" "sim\amtgc_adaptive_test.vvp" "%SH%\generic_timer.v %T4R%\junction_controller_adaptive.v %T3R%\ped_arbiter.v %T3R%\green_wave_coordinator.v %T4R%\traffic_density.v %T4R%\adaptive_timing_controller.v %T4R%\amtgc_adaptive_top.v %T4T%\tb_amtgc_adaptive.v"
call :RUN_TB "tb_amtgc_stress" "sim\amtgc_stress_test.vvp" "%SH%\generic_timer.v %T4R%\junction_controller_adaptive.v %T3R%\ped_arbiter.v %T3R%\green_wave_coordinator.v %T4R%\traffic_density.v %T4R%\adaptive_timing_controller.v %T4R%\amtgc_adaptive_top.v %T5T%\tb_amtgc_stress.v"

REM Update task-wise waveform folders from generated VCDs
copy /Y "sim\waveforms\timer_waveform.vcd" "Task_02_Parameterized_RTL_Design\waveforms\" >nul
copy /Y "sim\waveforms\junction_waveform.vcd" "Task_02_Parameterized_RTL_Design\waveforms\" >nul
copy /Y "sim\waveforms\ped_arbiter_waveform.vcd" "Task_03_System_Integration\waveforms\" >nul
copy /Y "sim\waveforms\green_wave_waveform.vcd" "Task_03_System_Integration\waveforms\" >nul
copy /Y "sim\waveforms\amtgc_top_waveform.vcd" "Task_03_System_Integration\waveforms\" >nul
copy /Y "sim\waveforms\traffic_density_waveform.vcd" "Task_04_Traffic_Adaptive_Timing\waveforms\" >nul
copy /Y "sim\waveforms\adaptive_timing_waveform.vcd" "Task_04_Traffic_Adaptive_Timing\waveforms\" >nul
copy /Y "sim\waveforms\amtgc_adaptive_waveform.vcd" "Task_04_Traffic_Adaptive_Timing\waveforms\" >nul
copy /Y "sim\waveforms\amtgc_stress_waveform.vcd" "Task_05_Unified_Verification_Stress_Testing\waveforms\" >nul

echo ============================================================================
echo  FINAL REGRESSION SUMMARY: PASSED = !TB_PASS!, FAILED = !TB_FAIL!
echo ============================================================================
popd
if !TB_FAIL! GTR 0 exit /b 1
exit /b 0

:RUN_TB
set "TB_NAME=%~1"
set "OUT_VVP=%~2"
set "SRCS=%~3"
echo.
echo [RUNNING] %TB_NAME%
"%IVERILOG%" -g2001 -Wall -o "%OUT_VVP%" %SRCS%
if errorlevel 1 (
    echo [FAIL] %TB_NAME% - compilation error
    set /a TB_FAIL+=1
    exit /b 0
)
"%VVP%" "%OUT_VVP%"
if errorlevel 1 (
    echo [FAIL] %TB_NAME% - simulation failure
    set /a TB_FAIL+=1
    exit /b 0
)
echo [PASS] %TB_NAME%
set /a TB_PASS+=1
exit /b 0
