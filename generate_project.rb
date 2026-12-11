#!/usr/bin/env ruby
# WARNING: only run this before `pod install`.
# It recreates DidiDada.xcodeproj and removes CocoaPods integration;
# run `pod install` again afterwards if you re-run this script.
require 'xcodeproj'
require 'fileutils'

root = File.expand_path(__dir__)
project_path = File.join(root, 'DidiDada.xcodeproj')
FileUtils.rm_rf(project_path)

project = Xcodeproj::Project.new(project_path)
target = project.new_target(:application, 'DidiDada', :ios, '14.0')

source_group = project.main_group.new_group('DidiDada', 'DidiDada')
swift_refs = []
resource_refs = []

def walk(group, directory, root, swift_refs, resource_refs)
  Dir.children(directory).sort.each do |entry|
    full = File.join(directory, entry)
    if File.directory?(full)
      if entry.end_with?('.xcassets') || entry.end_with?('.bundle') || entry.end_with?('.storyboard')
        ref = group.new_file(entry)
        resource_refs << ref
      else
        subgroup = group.new_group(entry, entry)
        walk(subgroup, full, root, swift_refs, resource_refs)
      end
    elsif entry.end_with?('.swift')
      ref = group.new_file(entry)
      swift_refs << ref
    elsif entry == 'Info.plist'
      group.new_file(entry)
    elsif entry.end_with?('.xcprivacy')
      ref = group.new_file(entry)
      resource_refs << ref
    end
  end
end

walk(source_group, File.join(root, 'DidiDada'), root, swift_refs, resource_refs)
target.add_file_references(swift_refs)
target.add_resources(resource_refs)

configs = {
  'Debug' => {
    'SWIFT_OPTIMIZATION_LEVEL' => '-Onone',
    'SWIFT_ACTIVE_COMPILATION_CONDITIONS' => 'DEBUG',
    'GCC_PREPROCESSOR_DEFINITIONS' => ['DEBUG=1', '$(inherited)']
  },
  'Release' => {
    'SWIFT_OPTIMIZATION_LEVEL' => '-O',
    'SWIFT_COMPILATION_MODE' => 'wholemodule'
  }
}

target.build_configurations.each do |config|
  settings = configs[config.name] || {}
  settings.each { |key, value| config.build_settings[key] = value }
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.kian.dididada'
  config.build_settings['PRODUCT_NAME'] = 'DidiDada'
  config.build_settings['INFOPLIST_FILE'] = 'DidiDada/Resources/Info.plist'
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '14.0'
  config.build_settings['SWIFT_VERSION'] = '5.0'
  config.build_settings['TARGETED_DEVICE_FAMILY'] = '1'
  config.build_settings['ASSETCATALOG_COMPILER_APPICON_NAME'] = 'AppIcon'
  config.build_settings['ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME'] = 'AccentColor'
  config.build_settings['GENERATE_INFOPLIST_FILE'] = 'NO'
  config.build_settings['CURRENT_PROJECT_VERSION'] = '1'
  config.build_settings['MARKETING_VERSION'] = '1.0.0'
  config.build_settings['CODE_SIGN_STYLE'] = 'Automatic'
  config.build_settings['DEVELOPMENT_TEAM'] = ''
  config.build_settings['ENABLE_USER_SCRIPT_SANDBOXING'] = 'NO'
  config.build_settings['SUPPORTED_PLATFORMS'] = 'iphoneos iphonesimulator'
  config.build_settings['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks']
  config.build_settings['SWIFT_EMIT_LOC_STRINGS'] = 'NO'
  config.build_settings['CLANG_ENABLE_MODULES'] = 'YES'
end

project.save

scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(target)
scheme.set_launch_target(target)
scheme.save_as(project_path, 'DidiDada', true)

puts "Generated #{project_path} with #{swift_refs.count} Swift files and #{resource_refs.count} resources"
