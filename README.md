# cRIO-Dev-CICD-Repo

<!-- labview-ci:dashboard -->
## LabVIEW CI

[![LabVIEW CI dashboard](https://img.shields.io/badge/LabVIEW%20CI-dashboard-2ea44f)](https://mipetrov-ni.github.io/cRIO-Dev-CICD-Repo/)

LabVIEW CI runs on every pull request. See the [**CI dashboard**](https://mipetrov-ni.github.io/cRIO-Dev-CICD-Repo/) for build status, VI Analyzer results, VI diffs, and mass-compile reports.

### cRIO FPGA support in the Windows worker

[Build LabVIEW CI Image](.github/workflows/build-labview-image.yml) bakes and verifies the pinned LabVIEW 2026 FPGA Module after installing the normal VIPC dependencies, including STM. Run it in `replace` mode to update the default tags used by dashboard actions; actions pinned to another tag are unchanged. The full [Dragon manifest](./Source/LV%20Project.dragon) remains unselected for worker staging: this bake does not install the RT Module or Vivado, and it does not establish that either project VI compiles.

### Experimental cRIO container build

In GitHub Actions, manually run [Test cRIO FPGA Build in Windows Container](.github/workflows/test-crio-windows-build.yml). It starts from this repository's existing Windows worker (`:latest`), so use a worker that already includes the STM dependency from [my-app.vipc](./Source/my-app.vipc). The test image exists only for that run; it does not publish or replace any worker tag.

The experimental image installs and verifies the FPGA Module and Vivado pins from [LV Project.dragon](./Source/LV%20Project.dragon) directly using NIPM. It does not install the Real-Time Module, whose NI-VISA dependency failed to install in the container. Keep the FPGA and Vivado pins in the [test installer](.github/docker/install-crio-build-tools.ps1) in sync with the manifest. This does not enable NIPM entries in regular worker builds.

The workflow attempts a fresh `Fpga.Main` compilation and uploads the build report and any verified new bitfile. It does not test an RT build. License availability and CompactRIO target support on the starting worker can still affect the result.

For installer diagnostics, enable `diagnose_installs` when dispatching the workflow. It installs the FPGA Module and Vivado in separate disposable containers from the same worker image. It skips compilation and uploads separate console, NIPM, and available verbose MSI logs, including when an install fails.

To check whether the FPGA Module fixes the missing FPGA support files, enable `mass_compile_fpga_only` instead. This mode bakes the FPGA Module without requesting Vivado or the RT Module, then runs the same LabVIEW Mass Compile operation as normal CI. Inspect the uploaded report and log for `Fpga.Main.vi` and `Rt.Main.vi`; Mass Compile can report partial success, and this mode does not generate a bitfile or replace the default worker.
