import Foundation

@MainActor
final class PageLoadWaiter {
    private var sawLoading = false
    private(set) var isFinished = false
    private var continuation: CheckedContinuation<Bool, Never>?
    var observation: AnyObject?

    // Records a change of the page's loading state.
    func loadingChanged(_ isLoading: Bool) {
        if isLoading {
            sawLoading = true
        } else if sawLoading {
            finish(loaded: true)
        }
    }

    // Ends the wait for a same-document step (back to a hash), which changes the URL without loading.
    func urlChangedWithoutLoading() {
        finish(loaded: true)
    }

    // Waits until a started load ends; returns false when the timeout passes first.
    func wait(timeout: TimeInterval) async -> Bool {
        if isFinished { return true }
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
                self?.finish(loaded: false)
            }
        }
    }

    // Resumes the waiting caller and stops observing.
    private func finish(loaded: Bool) {
        if loaded { isFinished = true }
        observation = nil
        let pending = continuation
        continuation = nil
        pending?.resume(returning: loaded)
    }
}
