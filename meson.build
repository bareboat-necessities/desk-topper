project('desk-topper', 'cpp',
  version: '0.4.0',
  default_options: ['warning_level=3', 'cpp_std=c++20'])

if host_machine.system() == 'windows'
  add_project_link_arguments(['-static-libstdc++', '-static-libgcc'], language: 'cpp')
endif

gtkmm    = dependency('gtkmm-3.0', required: true)
fc       = dependency('fontconfig', required: true)
pangoft2 = dependency('pangoft2', required: true)

sources = files(
  'src/main.cpp',
  'src/MainApp.cpp',
  'src/MainWindow.cpp',
  'src/Desktop.cpp',
  'src/DesktopIcon.cpp',
  'src/Icons.cpp',
  'src/RuntimeEnv.cpp',
  'src/FontRegistry.cpp'
)

executable('desk-topper',
  sources: sources,
  include_directories: include_directories('src'),
  dependencies: [gtkmm, fc, pangoft2],
  install: true)

# Install bundled fonts (script populates assets/fonts before build in CI)
install_subdir('assets/fonts',
  install_dir: join_paths(get_option('datadir'), 'desk-topper', 'fonts'),
  strip_directory: true)

install_data('assets/desk-topper.json',
  install_dir: join_paths(get_option('datadir'), 'desk-topper'))
