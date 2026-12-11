platform :ios, '14.0'
use_frameworks! :linkage => :static

target 'DidiDada' do
  pod 'Alamofire', '5.11.1'
  pod 'RxSwift', '6.9.0'
  pod 'RxCocoa', '6.9.0'
  pod 'RxAlamofire', '6.1.1'
  pod 'Kingfisher', '8.12.0'
  pod 'SnapKit', '5.7.1'
  pod 'SwifterSwift', '7.0.0'
  pod 'KafkaRefresh', '1.7.0'
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '14.0'
      config.build_settings['ENABLE_BITCODE'] = 'NO'
    end
  end
end
