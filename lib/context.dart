/// A typed identity token for a scalar value stored in [MambaContext].
///
/// Create and share the same key instance between the code that writes a value
/// and the code that reads it. Keys are typed by the primitive returned from
/// [MambaContext.get]. Each construction creates a distinct state slot; retain
/// a non-const key (for example, in a top-level `final`) to share that slot.
class MambaContextKey<T extends Object> {
  new();

  bool _accepts(MambaContextValue<Object> value) {
    if (T == String) return value is MambaContextString;
    if (T == bool) return value is MambaContextBool;
    if (T == int) return value is MambaContextInt;
    if (T == double) return value is MambaContextDouble;
    return false;
  }
}

/// A closed scalar value that can be stored in [MambaContext].
///
/// Applications cannot add context value variants. Use one of
/// [MambaContextString], [MambaContextBool], [MambaContextInt], or
/// [MambaContextDouble] to store hook state.
sealed class MambaContextValue<T extends Object> {
  const new(this.value);

  /// The scalar wrapped by this context value.
  final T value;
}

/// A [String] value stored in [MambaContext].
final class MambaContextString extends MambaContextValue<String> {
  const new(super.value);
}

/// A [bool] value stored in [MambaContext].
final class MambaContextBool extends MambaContextValue<bool> {
  const new(super.value);
}

/// An [int] value stored in [MambaContext].
final class MambaContextInt extends MambaContextValue<int> {
  const new(super.value);
}

/// A [double] value stored in [MambaContext].
final class MambaContextDouble extends MambaContextValue<double> {
  const new(super.value);
}

/// Mutable state scoped to an executor and shared by all of its executions.
///
/// Reusing an executor intentionally retains values between calls to
/// `execute`; create another executor when an isolated context is required.
/// Context is a scalar hook-state bag, not a dependency container: the value
/// hierarchy is sealed to [MambaContextString], [MambaContextBool],
/// [MambaContextInt], and [MambaContextDouble], so no application can store a
/// domain object here. Environment variables and configuration files remain
/// application responsibilities.
class MambaContext {
  final Map<MambaContextKey<Object>, MambaContextValue<Object>> _values = {};

  /// Associates [value] with its typed [key].
  void set<T extends Object>(
    MambaContextKey<T> key,
    MambaContextValue<T> value,
  ) {
    if (!key._accepts(value)) {
      throw ArgumentError.value(
        value,
        'value',
        'does not match the primitive type of the context key',
      );
    }
    _values[key] = value;
  }

  /// Returns the unwrapped primitive associated with [key], if one has been
  /// set. An unset key returns `null`; `null` cannot be stored.
  T? get<T extends Object>(MambaContextKey<T> key) {
    final value = _values[key];
    return value?.value as T?;
  }
}

/// A read-only view of a [MambaContext] supplied to ordinary command hooks
/// and persistent post-hooks.
///
/// It exposes [get] and nothing else, and deliberately does not expose the
/// instance it wraps. A subclass of [MambaContext] therefore adds members no
/// command or persistent post-hook can reach, because they receive this view.
class MambaReadContext(final MambaContext _context) {
  /// Returns the unwrapped primitive associated with [key], if one has been
  /// set.
  T? get<T extends Object>(MambaContextKey<T> key) {
    return _context.get(key);
  }
}
