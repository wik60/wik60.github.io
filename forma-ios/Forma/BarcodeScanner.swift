import UIKit
import VisionKit
import Vision

/// Skaner kodów kreskowych na żywo z aparatu (VisionKit, iOS 16+).
final class BarcodeScanner: NSObject, DataScannerViewControllerDelegate {
    private var completion: ((String?) -> Void)?
    private weak var scannerVC: DataScannerViewController?

    func present(from host: UIViewController, completion: @escaping (String?) -> Void) {
        guard DataScannerViewController.isSupported, DataScannerViewController.isAvailable else {
            completion(nil)
            return
        }
        self.completion = completion

        let vc = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        vc.delegate = self
        vc.navigationItem.title = "Skanuj kod kreskowy"
        vc.navigationItem.leftBarButtonItem = UIBarButtonItem(
            systemItem: .cancel,
            primaryAction: UIAction { [weak self] _ in self?.finish(nil) }
        )
        scannerVC = vc

        let nav = UINavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .fullScreen
        host.present(nav, animated: true) {
            try? vc.startScanning()
        }
    }

    func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
        for item in addedItems {
            if case .barcode(let barcode) = item, let code = barcode.payloadStringValue {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                finish(code)
                return
            }
        }
    }

    private func finish(_ code: String?) {
        guard let done = completion else { return }
        completion = nil
        scannerVC?.stopScanning()
        scannerVC?.navigationController?.dismiss(animated: true)
        done(code)
    }
}
