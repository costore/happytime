import ManagedSettings
import ManagedSettingsUI
import UIKit

final class ShieldAppearance: ShieldConfigurationDataSource {
    private var screen: ShieldConfiguration {
        let detail: String
        if #available(iOS 26.5, *) {
            detail = FamilyCopy.message
        } else {
            detail = FamilyCopy.message + "\n" + localized("请打开「再玩亿分钟」输入家长密码。")
        }
        let icon = Bundle(for: Self.self).path(forResource: "Sleepy", ofType: "png").flatMap(UIImage.init(contentsOfFile:))
        return ShieldConfiguration(
            backgroundBlurStyle: .extraLight,
            backgroundColor: BrandColors.shieldBackground,
            icon: icon?.preparingThumbnail(of: CGSize(width: 112, height: 112)) ?? icon,
            title: .init(text: FamilyCopy.title, color: BrandColors.ink),
            subtitle: .init(text: detail, color: BrandColors.lockMessage),
            primaryButtonLabel: .init(text: FamilyCopy.summon, color: BrandColors.ink),
            primaryButtonBackgroundColor: BrandColors.sun
        )
    }

    override func configuration(shielding application: Application) -> ShieldConfiguration { screen }
    override func configuration(shielding application: Application,
                                in category: ActivityCategory) -> ShieldConfiguration { screen }
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { screen }
    override func configuration(shielding webDomain: WebDomain,
                                in category: ActivityCategory) -> ShieldConfiguration { screen }
}
