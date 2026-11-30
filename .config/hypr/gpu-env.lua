-- Згенеровано tools/powerd (Win+I → Живлення → Відеокарта). Перезаписується.
-- Режим: igpu
hl.env("__NV_PRIME_RENDER_OFFLOAD", "0")
hl.env("__NV_PRIME_RENDER_OFFLOAD_PROVIDER", "")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "mesa")
hl.env("__VK_LAYER_NV_optimus", "non_NVIDIA_only")
hl.env("__EGL_VENDOR_LIBRARY_FILENAMES", "/usr/share/glvnd/egl_vendor.d/50_mesa.json")
hl.env("VK_DRIVER_FILES", "/usr/share/vulkan/icd.d/intel_icd.json")
do local f = io.open("/dev/dri/igpu", "r"); if f then f:close(); hl.env("AQ_DRM_DEVICES", "/dev/dri/igpu") end end
