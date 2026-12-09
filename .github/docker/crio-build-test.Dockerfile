# escape=`
ARG WINDOWS_WORKER_IMAGE
FROM ${WINDOWS_WORKER_IMAGE}

ARG CRIO_PACKAGE_SET=both
COPY install-crio-build-tools.ps1 C:/install-crio-build-tools.ps1
RUN powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "& 'C:\install-crio-build-tools.ps1' -PackageSet $env:CRIO_PACKAGE_SET"
