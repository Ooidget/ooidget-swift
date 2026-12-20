import Foundation

private func _dialogTitle(_ key: LocalizedStringKey) -> String { key.key }
private func _dialogTitle(_ text: Text) -> String { text.string }
private func _dialogTitle(_ resource: LocalizedStringResource) -> String { resource.key }

extension View {
    private func alertPresenting<T, A: View>(
        _ title: String, isPresented: Binding<Bool>, data: T?, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alert(title, isPresented: isPresented) {
            if let data { actions(data) }
        }
    }
    private func alertPresenting<T, A: View, M: View>(
        _ title: String, isPresented: Binding<Bool>, data: T?, @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alert(title, isPresented: isPresented) {
            if let data { actions(data) }
        } message: {
            if let data { message(data) }
        }
    }
    private func confirmationPresenting<T, A: View>(
        _ title: String, isPresented: Binding<Bool>, titleVisibility: Visibility, data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented) {
            if let data { actions(data) }
        }
    }
    private func confirmationPresenting<T, A: View, M: View>(
        _ title: String, isPresented: Binding<Bool>, titleVisibility: Visibility, data: T?,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented) {
            if let data { actions(data) }
        } message: {
            if let data { message(data) }
        }
    }
    private func itemBinding<T>(_ item: Binding<T?>) -> Binding<Bool> {
        Binding(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } })
    }
    @_disfavoredOverload public func alert<E: Error, A: View>(
        error: Binding<E?>, @ViewBuilder actions: () -> A
    ) -> some View {
        alert(
            "Error",
            isPresented: Binding(
                get: { error.wrappedValue != nil }, set: { if !$0 { error.wrappedValue = nil } })
        ) {
            if error.wrappedValue != nil { actions() }
        }
    }
    public func alert<E: LocalizedError, A: View>(
        error: Binding<E?>, @ViewBuilder actions: () -> A
    ) -> some View {
        alert(
            error.wrappedValue?.errorDescription ?? "Error",
            isPresented: Binding(
                get: { error.wrappedValue != nil }, set: { if !$0 { error.wrappedValue = nil } })
        ) {
            if error.wrappedValue != nil { actions() }
        }
    }
    @_disfavoredOverload public func alert<E: Error, A: View, M: View>(
        error: Binding<E?>, @ViewBuilder actions: (E) -> A, @ViewBuilder message: (E) -> M
    ) -> some View {
        alertPresenting(
            "Error",
            isPresented: Binding(
                get: { error.wrappedValue != nil }, set: { if !$0 { error.wrappedValue = nil } }),
            data: error.wrappedValue, actions: actions, message: message)
    }
    public func alert<E: LocalizedError, A: View, M: View>(
        error: Binding<E?>, @ViewBuilder actions: (E) -> A, @ViewBuilder message: (E) -> M
    ) -> some View {
        alertPresenting(
            error.wrappedValue?.errorDescription ?? "Error",
            isPresented: Binding(
                get: { error.wrappedValue != nil }, set: { if !$0 { error.wrappedValue = nil } }),
            data: error.wrappedValue, actions: actions, message: message)
    }
    public func alert<E: LocalizedError, A: View>(
        isPresented: Binding<Bool>, error: E?, @ViewBuilder actions: () -> A
    ) -> some View {
        alert(error?.errorDescription ?? "Error", isPresented: isPresented) {
            if error != nil { actions() }
        }
    }
    public func alert<E: LocalizedError, A: View, M: View>(
        isPresented: Binding<Bool>, error: E?, @ViewBuilder actions: (E) -> A, @ViewBuilder message: (E) -> M
    ) -> some View {
        alertPresenting(
            error?.errorDescription ?? "Error", isPresented: isPresented, data: error, actions: actions,
            message: message)
    }
    public func alert(isPresented: Binding<Bool>, content: () -> Alert) -> some View {
        let alert = content()
        return self.alert(alert.title.string, isPresented: isPresented) {
            if let primary = alert.primary {
                Button(primary.label.string) { primary.action?() }
            }
            if let secondary = alert.secondary {
                Button(secondary.label.string) { secondary.action?() }
            }
        } message: {
            if let message = alert.message { message }
        }
    }
    public func alert<Item: Identifiable>(
        item: Binding<Item?>, content: (Item) -> Alert
    ) -> some View {
        let title = item.wrappedValue.map { content($0).title.string } ?? ""
        return alert(title, isPresented: itemBinding(item)) {
            if let value = item.wrappedValue {
                let alert = content(value)
                if let primary = alert.primary {
                    Button(primary.label.string) { primary.action?() }
                }
                if let secondary = alert.secondary {
                    Button(secondary.label.string) { secondary.action?() }
                }
            }
        } message: {
            if let value = item.wrappedValue, let message = content(value).message { message }
        }
    }
    public func alert<A: View, T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresenting(_dialogTitle(titleKey), isPresented: isPresented, data: data, actions: actions)
    }
    public func alert<A: View, M: View, T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresenting(
            _dialogTitle(titleKey), isPresented: isPresented, data: data, actions: actions, message: message)
    }
    @_disfavoredOverload
    public func alert<A: View, T>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresenting(_dialogTitle(titleResource), isPresented: isPresented, data: data, actions: actions)
    }
    @_disfavoredOverload
    public func alert<A: View, M: View, T>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresenting(
            _dialogTitle(titleResource), isPresented: isPresented, data: data, actions: actions, message: message)
    }
    public func alert<A: View, T>(
        _ text: Text, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresenting(_dialogTitle(text), isPresented: isPresented, data: data, actions: actions)
    }
    public func alert<A: View, M: View, T>(
        _ text: Text, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresenting(_dialogTitle(text), isPresented: isPresented, data: data, actions: actions, message: message)
    }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View, T>(
        _ title: S, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresenting(String(title), isPresented: isPresented, data: data, actions: actions)
    }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View, M: View, T>(
        _ title: S, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresenting(String(title), isPresented: isPresented, data: data, actions: actions, message: message)
    }
    public func alert<A: View, T>(
        _ titleKey: LocalizedStringKey, item data: Binding<T?>, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresenting(
            _dialogTitle(titleKey), isPresented: itemBinding(data), data: data.wrappedValue, actions: actions)
    }
    public func alert<A: View, M: View, T>(
        _ titleKey: LocalizedStringKey, item data: Binding<T?>, @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresenting(
            _dialogTitle(titleKey), isPresented: itemBinding(data), data: data.wrappedValue, actions: actions,
            message: message)
    }
    @_disfavoredOverload
    public func alert<A: View, T>(
        _ titleResource: LocalizedStringResource, item data: Binding<T?>, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresenting(
            _dialogTitle(titleResource), isPresented: itemBinding(data), data: data.wrappedValue, actions: actions)
    }
    @_disfavoredOverload
    public func alert<A: View, M: View, T>(
        _ titleResource: LocalizedStringResource, item data: Binding<T?>, @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresenting(
            _dialogTitle(titleResource), isPresented: itemBinding(data), data: data.wrappedValue, actions: actions,
            message: message)
    }
    public func alert<A: View, T>(
        _ text: Text, item data: Binding<T?>, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresenting(_dialogTitle(text), isPresented: itemBinding(data), data: data.wrappedValue, actions: actions)
    }
    public func alert<A: View, M: View, T>(
        _ text: Text, item data: Binding<T?>, @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresenting(
            _dialogTitle(text), isPresented: itemBinding(data), data: data.wrappedValue, actions: actions,
            message: message)
    }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View, T>(
        _ title: S, item data: Binding<T?>, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresenting(String(title), isPresented: itemBinding(data), data: data.wrappedValue, actions: actions)
    }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View, M: View, T>(
        _ title: S, item data: Binding<T?>, @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresenting(
            String(title), isPresented: itemBinding(data), data: data.wrappedValue, actions: actions, message: message)
    }
    public func confirmationDialog<A: View>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleKey), isPresented: isPresented, titleVisibility: titleVisibility, data: true
        ) { _ in actions() }
    }
    public func confirmationDialog<A: View, M: View>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        confirmationDialog(_dialogTitle(titleKey), isPresented: isPresented) {
            actions()
        } message: {
            message()
        }
    }
    @_disfavoredOverload
    public func confirmationDialog<A: View>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleResource), isPresented: isPresented, titleVisibility: titleVisibility, data: true
        ) { _ in actions() }
    }
    @_disfavoredOverload
    public func confirmationDialog<A: View, M: View>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        confirmationDialog(_dialogTitle(titleResource), isPresented: isPresented) {
            actions()
        } message: {
            message()
        }
    }
    public func confirmationDialog<A: View>(
        _ text: Text, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(text), isPresented: isPresented, titleVisibility: titleVisibility, data: true
        ) { _ in actions() }
    }
    public func confirmationDialog<A: View, M: View>(
        _ text: Text, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        confirmationDialog(_dialogTitle(text), isPresented: isPresented) {
            actions()
        } message: {
            message()
        }
    }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View>(
        _ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationPresenting(String(title), isPresented: isPresented, titleVisibility: titleVisibility, data: true) {
            _ in actions()
        }
    }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View, M: View>(
        _ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        confirmationDialog(String(title), isPresented: isPresented) {
            actions()
        } message: {
            message()
        }
    }
    public func confirmationDialog<A: View, T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleKey), isPresented: isPresented, titleVisibility: titleVisibility, data: data,
            actions: actions)
    }
    public func confirmationDialog<A: View, M: View, T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleKey), isPresented: isPresented, titleVisibility: titleVisibility, data: data,
            actions: actions,
            message: message)
    }
    @_disfavoredOverload
    public func confirmationDialog<A: View, T>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleResource), isPresented: isPresented, titleVisibility: titleVisibility, data: data,
            actions: actions)
    }
    @_disfavoredOverload
    public func confirmationDialog<A: View, M: View, T>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleResource), isPresented: isPresented, titleVisibility: titleVisibility, data: data,
            actions: actions,
            message: message)
    }
    public func confirmationDialog<A: View, T>(
        _ text: Text, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(text), isPresented: isPresented, titleVisibility: titleVisibility, data: data, actions: actions
        )
    }
    public func confirmationDialog<A: View, M: View, T>(
        _ text: Text, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(text), isPresented: isPresented, titleVisibility: titleVisibility, data: data,
            actions: actions,
            message: message)
    }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View, T>(
        _ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationPresenting(
            String(title), isPresented: isPresented, titleVisibility: titleVisibility, data: data, actions: actions)
    }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View, M: View, T>(
        _ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationPresenting(
            String(title), isPresented: isPresented, titleVisibility: titleVisibility, data: data, actions: actions,
            message: message)
    }
    public func confirmationDialog<A: View, T>(
        _ titleKey: LocalizedStringKey, item data: Binding<T?>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleKey), isPresented: itemBinding(data), titleVisibility: titleVisibility,
            data: data.wrappedValue,
            actions: actions)
    }
    public func confirmationDialog<A: View, M: View, T>(
        _ titleKey: LocalizedStringKey, item data: Binding<T?>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleKey), isPresented: itemBinding(data), titleVisibility: titleVisibility,
            data: data.wrappedValue,
            actions: actions, message: message)
    }
    @_disfavoredOverload
    public func confirmationDialog<A: View, T>(
        _ titleResource: LocalizedStringResource, item data: Binding<T?>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleResource), isPresented: itemBinding(data), titleVisibility: titleVisibility,
            data: data.wrappedValue,
            actions: actions)
    }
    @_disfavoredOverload
    public func confirmationDialog<A: View, M: View, T>(
        _ titleResource: LocalizedStringResource, item data: Binding<T?>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(titleResource), isPresented: itemBinding(data), titleVisibility: titleVisibility,
            data: data.wrappedValue,
            actions: actions, message: message)
    }
    public func confirmationDialog<A: View, T>(
        _ text: Text, item data: Binding<T?>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(text), isPresented: itemBinding(data), titleVisibility: titleVisibility,
            data: data.wrappedValue,
            actions: actions)
    }
    public func confirmationDialog<A: View, M: View, T>(
        _ text: Text, item data: Binding<T?>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationPresenting(
            _dialogTitle(text), isPresented: itemBinding(data), titleVisibility: titleVisibility,
            data: data.wrappedValue,
            actions: actions, message: message)
    }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View, T>(
        _ title: S, item data: Binding<T?>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationPresenting(
            String(title), isPresented: itemBinding(data), titleVisibility: titleVisibility, data: data.wrappedValue,
            actions: actions)
    }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View, M: View, T>(
        _ title: S, item data: Binding<T?>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationPresenting(
            String(title), isPresented: itemBinding(data), titleVisibility: titleVisibility, data: data.wrappedValue,
            actions: actions, message: message)
    }
}
