# cRIO-Dev-CICD-Repo

<!-- labview-ci:dashboard -->
## LabVIEW CI

[![LabVIEW CI dashboard](https://img.shields.io/badge/LabVIEW%20CI-dashboard-2ea44f)](https://mipetrov-ni.github.io/cRIO-Dev-CICD-Repo/)

LabVIEW CI runs on every pull request. See the [**CI dashboard**](https://mipetrov-ni.github.io/cRIO-Dev-CICD-Repo/) for build status, VI Analyzer results, VI diffs, and mass-compile reports.

### Experimental cRIO container build

In GitHub Actions, manually run [Test cRIO FPGA Build in Windows Container](.github/workflows/test-crio-windows-build.yml). It starts from this repository's existing Windows worker (`:latest`), so use a worker that already includes the STM dependency from [my-app.vipc](./Source/my-app.vipc). The test image exists only for that run; it does not publish or replace any worker tag.

The experimental image installs and verifies the three NI package pins from [LV Project.dragon](./Source/LV%20Project.dragon) directly using NIPM. Keep those pins and the [test installer](.github/docker/install-crio-build-tools.ps1) in sync. This does not enable NIPM entries in regular worker builds.

The workflow attempts a fresh `Fpga.Main` compilation and uploads the build report and any verified new bitfile. It verifies installation of the Real-Time Module, but [MyProject.lvproj](./Source/MyProject.lvproj) has no RT application build specification, so it does not test an RT build. License availability and CompactRIO target support on the starting worker can still affect the result.
