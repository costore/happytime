# 快乐时光

把自己的 iPhone 暂时借给孩子前，家长可以约定一段使用时间。默认「整机计时」无需选择任何应用。倒计时内照常用手机，到时通过 iOS 的「屏幕使用时间」限制可管控的应用和网站。普通 iOS 应用无法直接熄屏或调出系统密码锁屏，本应用和系统豁免的功能会保留。

项目使用 SwiftUI，无第三方库，最低部署版本为 iOS 17。用 Xcode 27 打开 `HappyTime.xcodeproj`，选择 `HappyTime` 方案。

## 把手机借给孩子

1. 打开「快乐时光」，选 30 分钟或其他时长，点「开始计时」。首次使用需由家长设置并确认一个独立的 6 位数字密码。以后输入原密码，没有出厂密码。
2. 在确认页保留「整机计时」。真机首次使用选「我的手机」，授权「屏幕使用时间」。如果只想给几款应用限时，可改用「指定应用」，其余应用始终可用。
3. 如需防卸载，打开「防止卸载」。这个选项会请求系统暂时禁止删除手机上的**所有 App**，也会影响其他应用。它默认关闭，启用后会记住选择。家长可在确认页更改。
4. 确认时长和范围，点下方「开始计时」再交出手机。切换应用、锁屏或退出「快乐时光」均不暂停计时。计时中只有家长验证密码后才能修改范围、重新计时或结束。
5. 到时后显示「今日快乐额度已用完。请自觉上交手机，争取明日宽大处理。」点「【召唤家长】」进入本机密码验证，不打电话或发送消息。家长可重新计时或解除限制。时间到后不会自动清除防卸载，家长结束计时或解除限制时会撤销本应用设置的删除限制。

已有计时或从旧版升级时，原密码和选择会保留。点「家长管理」或「【召唤家长】」，输入原密码，打开「限时范围」，选择「整机计时」并保存。选择时长后点「重新计时」。升级不会擅自把已有的指定应用限制扩大到全机。

## 两种范围

| 范围 | 计时中 | 时间到 | 解除后 |
| --- | --- | --- | --- |
| 整机计时 | 应用和网站照常使用 | 限制所有可管控的应用和网站 | 清除本轮限制 |
| 指定应用 | 所选应用与其他应用均可使用 | 只限制所选应用 | 清除本轮限制 |

- 例如 14:00 选微信和抖音，开始 30 分钟计时。14:30 两款同时到时，无论分别使用了多久，地图不受影响。只对系统返回的应用令牌计时，指定模式可选 1 至 50 个应用。
- 支持 30 / 60 / 90 / 120 分钟和自定义 1–720 分钟。改范围沿用同一截止时间，重新计时才会设置新的截止时间。到时后修改范围会立即更新限制，不会按日自动重置。
- 限制使用 [ShieldSettings 的类别策略](https://developer.apple.com/documentation/managedsettings/shieldsettings/activitycategorypolicy) 和 [应用令牌](https://developer.apple.com/documentation/managedsettings/shieldsettings/applications-swift.property)。本应用保留家长入口。[Device Lock](https://developer.apple.com/documentation/devicemanagement/device-lock-command) 是设备管理命令，个人手机上的普通 App 不能据此强制系统锁屏。

## 家长密码和防卸载

- 家长的个人手机使用 [个人授权](https://developer.apple.com/documentation/familycontrols/authorizationcenter/requestauthorization(for:))。开启防卸载后，通过 [denyAppRemoval](https://developer.apple.com/documentation/managedsettings/applicationsettings/denyappremoval-swift.property) 申请限制删除所有 App。系统未提供个人授权下仅保护本应用的开关。机主仍可在系统设置中撤销授权。请勿把手机解锁密码告诉孩子。
- 如果是加入「家人共享」的儿童账户，在授权时选「孩子的手机」，由家长或监护人批准。此时 [iOS 对授权应用的删除保护](https://developer.apple.com/videos/play/wwdc2021/10123/) 随家庭授权生效，删除「快乐时光」需家长批准。无需再禁止删除所有其他 App。
- 首次设置请由家长完成。密码在钥匙串内保存为独立随机盐的 PBKDF2 校验值。连续输错 5 次需等 60 秒。冷却跨重启生效，切到后台关闭家长面板。可在「家长设置」验证后改密，请妥善保存密码。
- 主应用和扩展通过 App Group 读写同一轮计时和系统选择令牌。计时按截止日期恢复，已锁定的状态会持久保存。重新计时先注册新监控，再提交状态并注销旧监控。旧轮次的回调不会锁住新一轮。
- `TimeMonitor` 在系统调度结束时应用限制，`TimeShield` 定制拦截画面，`TimeAction` 只请求主应用显示密码入口。iOS 26.5 起可直接打开家长应用。较早版本需要手动打开「快乐时光」。

## 真机签名与验证

1. 在 `Config/Local.xcconfig` 填入自己的 `DEVELOPMENT_TEAM` 和唯一的 `APP_BUNDLE_ID`。项目默认使用 `group.$(APP_BUNDLE_ID)`。可在本地配置里指定自己的 `APP_GROUP_ID`。本地配置不纳入版本控制。
2. 为主应用及三个扩展设置同一个开发团队，在开发者账户中为四个标识启用 Family Controls 和相同的 App Group。项目中的 `Config/Family.entitlements` 已包含对应声明。参见 [Apple 的配置说明](https://developer.apple.com/documentation/xcode/configuring-family-controls)。TestFlight 和 App Store 分发另需为主应用及各扩展申请 [Family Controls 分发权限](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement)。
3. 在实际使用的 iPhone 上运行并完成系统授权。选「我的手机」和「整机计时」，开启防卸载。用一分钟测试，确认计时中几个不同类别的应用及网页仍可使用，检查是否可删除应用，不要实际删除。到时后检查前台应用、其他应用和网站的拦截情况。验证「【召唤家长】」和错误密码，输入正确密码解除后，检查使用及删除权限是否恢复。
4. 「指定应用」测试时勾选微信和抖音，保留地图未选。开始一分钟计时，确认三款均可打开。切到微信，保持前台直至到时，再打开抖音，两者都应出现到时提示，地图仍应正常打开。改选地图、取消微信并重新计时，再次到时应仅限制地图和抖音。
5. 另测锁屏到时、主应用退出、跨午夜、撤销授权与重新选择。[Device Activity](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter) 在设备使用时交付回调。系统调度可能有延迟。短时长把监控窗口起点向前移，满足 [至少 15 分钟的监控区间](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter/monitoringerror/intervaltooshort)，用户实际获得的时长不变。

## 在 Mac 上复测

从项目根目录运行，建议选空闲的测试模拟器。

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun simctl list devices available
# 先将 SIMULATOR_UDID 设为上一步列出的目标模拟器标识
Scripts/test.sh "$SIMULATOR_UDID"
```

脚本依次执行 Swift 核心测试、集成与界面测试、未签名真机 Release 编译。每次运行使用独立的测试应用标识，只清理当次创建的测试应用。界面测试会在两种模式中各等待一分钟，并将截图写入 `build/DerivedData/Logs/Test/` 的结果包。只运行核心测试可用 `swift test`。

在 Device Hub 中打开「快乐时光」，用「自定义时间」里的「1 分」预览。点「限时范围」或「已锁定范围」可试点示例应用。模拟器能验证倒计时、密码、范围、防卸载开关状态、系统时间表和到时文案。真实的应用选择、授权、跨应用拦截、禁止删除、系统后台回调和从拦截画面唤起主应用须在已签名的真机上验证。
