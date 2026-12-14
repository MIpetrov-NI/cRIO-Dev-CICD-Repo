# cRIO-Dev-CICD-Repo

<!-- labview-ci:dashboard -->
## LabVIEW CI

[![LabVIEW CI dashboard](https://img.shields.io/badge/LabVIEW%20CI-dashboard-2ea44f)](https://mipetrov-ni.github.io/cRIO-Dev-CICD-Repo/)

LabVIEW CI runs on every pull request. See the [**CI dashboard**](https://mipetrov-ni.github.io/cRIO-Dev-CICD-Repo/) for build status, VI Analyzer results, VI diffs, and mass-compile reports.

### cRIO FPGA support in the Windows worker

[Build LabVIEW CI Image](.github/workflows/build-labview-image.yml) bakes and verifies the pinned LabVIEW 2026 FPGA Module after installing the normal VIPC dependencies, including STM. Run it in `replace` mode to update the default tags used by dashboard actions; actions pinned to another tag are unchanged. The full [Dragon manifest](./Source/LV%20Project.dragon) remains unselected for worker staging: this bake does not install the RT Module or Vivado, and it does not establish that either project VI compiles.

To try Mass Compile with **both** the FPGA Module and the build-only RT subset, manually run [Mass Compile — Windows Container](.github/workflows/masscompile-windows-container.yml) with `fpga_rt_subset` enabled. The action extends the selected worker, verifies both package sets before compiling, and produces its usual Mass Compile report. The resulting image is disposable: it is not pushed to GHCR and does not replace existing worker tags. This does not build an RT executable or a new FPGA bitfile.

Enable `probe_crio_interface_dependencies` in the same workflow to resolve the pinned CompactRIO LabVIEW support and RIO FPGA driver packages on that disposable worker instead of compiling. The `crio-interface-plan` artifact lists what NIPM would install. This mode does not install either interface package or test driver installation.

Enable `install_crio_interfaces` (without simulation mode) to request a real installation of `ni-compactrio-labview-support` and `ni-rio-fpga-driver` at their pinned versions. NIPM still installs required dependencies, but not recommended packages. Mass Compile runs against `Source` only after a fresh container verifies the two packages and interface files. Installer diagnostics are uploaded even on failure. No worker tags are changed.

### Experimental cRIO container build

In GitHub Actions, manually run [Test cRIO FPGA Build in Windows Container](.github/workflows/test-crio-windows-build.yml). It starts from this repository's existing Windows worker (`:latest`), so use a worker that already includes the STM dependency from [my-app.vipc](./Source/my-app.vipc). The test image exists only for that run; it does not publish or replace any worker tag.

By default, the experimental image installs and verifies the FPGA Module and Vivado pins directly using NIPM. Keep the pins in the [test installer](.github/docker/install-crio-build-tools.ps1) in sync with [LV Project.dragon](./Source/LV%20Project.dragon). The workflow records the base image digest, Windows host version and default Docker isolation, and starting NIPM inventory. The configured LabVIEW release is 2026 Q3 (26.3), while the module pins are from the 26.1 feeds; a working base image alone does not establish module compatibility.

The workflow attempts a fresh `Fpga.Main` compilation and uploads the build report and any verified new bitfile. It does not test an RT build. License availability and CompactRIO target support on the starting worker can still affect the result.

For installer diagnostics, enable `probe_rt` to install only the Real-Time Module or `diagnose_installs` to try RT, FPGA, and Vivado in separate disposable containers from the same pinned worker. These modes skip compilation and upload console, NIPM, and available verbose MSI logs, including on failure. In the [previous combined install](https://github.com/MIpetrov-NI/cRIO-Dev-CICD-Repo/actions/runs/48371413198), `ni-visa-shared-components` version `8.0.2.49155-0+f3` failed with NIPM error `-125083`: `VisaSharedComponentsInstaller.exe` returned MSI error `1603` for `VisaSharedComponents64.msi`.

Use `include_rt` to gate a combined RT, FPGA, and Vivado image on a passing RT-only probe, then verify the installed packages in a fresh container before attempting the FPGA build. The workflow does not bypass a required dependency or publish the image. RT application qualification is separate: the project still needs an RT application build specification and a successful build that produces a fresh `.rtexe`.

Use `probe_rt_subset` to simulate installing only the pinned Linux RT build support, RT project providers, and RT license support packages. If NIPM's transaction mentions `ni-visa-shared-components`, the probe fails before installing any packages. Otherwise it attempts the subset and verifies the exact pins and the absence of that dependency. Check `rt_subset/transaction-plan.txt` and the installer logs in the run artifact. A pass establishes only that the subset installs; it does not prove that LabVIEW can build a `.rtexe`.

To check whether the FPGA Module fixes the missing FPGA support files, enable `mass_compile_fpga_only` instead. This mode bakes the FPGA Module without requesting Vivado or the RT Module, then runs the same LabVIEW Mass Compile operation as normal CI. Inspect the uploaded report and log for `Fpga.Main.vi` and `Rt.Main.vi`; Mass Compile can report partial success, and this mode does not generate a bitfile or replace the default worker.
