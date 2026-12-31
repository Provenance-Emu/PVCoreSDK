#if os(iOS)
import AVFoundation
import PVCoreBridge

/// Only the native backend touches the graph under its own locks. The worker
/// passes opaque node identities for validation and never reads node properties.
private struct NativeInsertRequest: @unchecked Sendable {
    let backend: PVNativeAudioRack
    let snapshot: [AVAudioUnit]
    let position: Int
    let identifier: String

    func perform() async throws {
        let progress = Progress(totalUnitCount: 1)
        let inserted = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let success = !progress.isCancelled &&
                        backend.editNativeInsert?(snapshot, from: NSNotFound, to: position, identifier: identifier) == true
                    continuation.resume(returning: success)
                }
            }
        } onCancel: {
            progress.cancel()
        }
        if !inserted {
            try Task.checkCancellation()
            throw LiveInsertError.native
        }
    }

    /// Never remove another instance if a route rebuild replaced the graph while loading.
    @MainActor func undo(component: DSPInsert) {
        let current = backend.nativeAudioUnits().compactMap { $0 as? AVAudioUnit }
        guard current.count == snapshot.count + 1, current.indices.contains(position),
              DSPInsert.identifier(for: current[position].audioComponentDescription) == component.id else { return }
        var retained = current
        retained.remove(at: position)
        guard retained.elementsEqual(snapshot, by: { $0 === $1 }) else { return }
        _ = backend.editNativeInsert?(current, from: position, to: NSNotFound, identifier: nil)
    }
}

/// A single rack operation. Moves use the final index, after removing the source.
public enum LiveInsertEdit {
    case add(DSPInsert)
    case remove(UUID)
    case move(UUID, to: Int)

    /// Preserve state and bypass changes saved while the extension was loading.
    static func mergingAddition(_ slot: DSPInsertSlot, original: [DSPInsertSlot], current: [DSPInsertSlot]) throws -> [DSPInsertSlot] {
        guard current.elementsEqual(original, by: { $0.id == $1.id && $0.component == $1.component }) else {
            throw LiveInsertError.changed
        }
        return current + [slot]
    }

    func applying(to rack: [DSPInsertSlot]) throws -> [DSPInsertSlot] {
        var result = rack
        switch self {
        case .add(let component):
            guard !DSPInsert.isMixerSend(component.description) else { throw LiveInsertError.incompatible }
            result.append(DSPInsertSlot(component: component.id, name: component.name))
        case .remove(let id):
            guard let index = rack.firstIndex(where: { $0.id == id }) else { throw LiveInsertError.changed }
            result.remove(at: index)
        case .move(let id, let destination):
            guard rack.indices.contains(destination), let index = rack.firstIndex(where: { $0.id == id }) else { throw LiveInsertError.changed }
            let item = result.remove(at: index)
            result.insert(item, at: destination)
        }
        return result
    }

    @MainActor
    func applyNative(to backend: PVNativeAudioRack, binding: NativeRackBinding, original: [DSPInsertSlot], updated: [DSPInsertSlot],
                     commitAddition: () throws -> Void = {}) async throws {
        let snapshot = backend.nativeAudioUnits().compactMap { $0 as? AVAudioUnit }
        let active = binding.bind(original, to: snapshot)
        var from = NSNotFound
        var to = NSNotFound
        switch self {
        case .add(let component):
            let description = component.description
            let identifier = "type:\(description.componentType) sub:\(description.componentSubType) manu:\(description.componentManufacturer)"
            let position = snapshot.firstIndex { DSPInsert.isMixerSend($0.audioComponentDescription) } ?? snapshot.count
            // Dolphin waits synchronously for AU instantiation. Let the main queue service
            // extension callbacks while Dolphin holds its graph and boot locks.
            let request = NativeInsertRequest(backend: backend, snapshot: snapshot, position: position, identifier: identifier)
            try Task.checkCancellation()
            try await request.perform()
            do {
                try Task.checkCancellation()
                try commitAddition()
            } catch {
                request.undo(component: component)
                throw error
            }
            return
        case .remove(let id), .move(let id, _):
            if let unit = active[id], let position = snapshot.firstIndex(of: unit) {
                from = position
                if case .move = self {
                    // Map the new rank among active slots back to a physical position.
                    // Missing plug-ins consume no bus. The built-in prefix stays untouched.
                    let positions = original.compactMap { active[$0.id] }.compactMap { snapshot.firstIndex(of: $0) }
                    let order = updated.compactMap { active[$0.id] }
                    guard let rank = order.firstIndex(of: unit), positions.indices.contains(rank) else { throw LiveInsertError.changed }
                    to = positions[rank]
                }
            }
        }
        guard backend.editNativeInsert?(snapshot, from: from, to: to, identifier: nil) == true else {
            throw LiveInsertError.native
        }
    }
}

enum LiveInsertError: LocalizedError {
    case changed, incompatible, native, busy

    var errorDescription: String? {
        switch self {
        case .changed: return "The audio graph changed. Try the edit again after playback resumes."
        case .incompatible: return "This effect doesn’t support the current audio format."
        case .native: return "Dolphin couldn’t apply the change. Check the effect and output format, then try again."
        case .busy: return "Audio Units are still loading. Try again in a moment."
        }
    }
}

enum LiveInsertGraph {
    /// Reconnect just the external stage. Retained plug-ins stay attached, including unsaved editor state.
    static func connect(_ next: [AVAudioUnit], replacing current: [AVAudioUnit], in engine: AVAudioEngine,
                        from input: AVAudioNode, to output: AVAudioNode, format: AVAudioFormat) throws {
        guard current != next else { return }
        func wire(_ old: [AVAudioUnit], _ new: [AVAudioUnit]) {
            engine.disconnectNodeOutput(input)
            for unit in old {
                engine.disconnectNodeOutput(unit)
                if !new.contains(unit) { engine.detach(unit) }
            }
            var previous = input
            for unit in new {
                if !old.contains(unit) { engine.attach(unit) }
                engine.connect(previous, to: unit, format: format)
                previous = unit
            }
            engine.connect(previous, to: output, format: format)
        }
        engine.pause()
        wire(current, next)
        do {
            try engine.start()
        } catch {
            wire(next, current)
            try engine.start()
            throw error
        }
    }
}
#endif
