// libsecret as OoidgetSecurity calls it: generic passwords, found by a service and an account. Only the plumbing of
// GLib's tables and lists is here; what the answers mean is Swift's.
#pragma once
#include <libsecret/secret.h>

static inline const SecretSchema* oo_secret_schema(void)
{
    static const SecretSchema schema = { "org.ooidget.GenericPassword",
                                         SECRET_SCHEMA_NONE,
                                         { { "service", SECRET_SCHEMA_ATTRIBUTE_STRING }, { "account", SECRET_SCHEMA_ATTRIBUTE_STRING }, { NULL, 0 } },
                                         0,
                                         NULL,
                                         NULL,
                                         NULL,
                                         NULL,
                                         NULL,
                                         NULL,
                                         NULL };
    return &schema;
}

static inline GHashTable* oo_secret_attributes(const char* service, const char* account) { return secret_attributes_build(oo_secret_schema(), "service", service, "account", account, NULL); }

typedef enum { OO_SECRET_FOUND, OO_SECRET_ABSENT, OO_SECRET_LOCKED, OO_SECRET_FAILED } OoSecretFound;

// The item's secret into `value` (unref it) and its label into `label` (g_free it) when OO_SECRET_FOUND. A locked item is asked to unlock first, which may
// show the desktop's prompt; one that stays locked is OO_SECRET_LOCKED.
static inline OoSecretFound oo_secret_find(const char* service, const char* account, SecretValue** value, char** label, GError** error)
{
    // (the service held, its session open, while its items' secrets are read: left to the search, libsecret 0.21 reads
    //  them through a service it has already let go, and crashes)
    SecretService* keyring = secret_service_get_sync(SECRET_SERVICE_OPEN_SESSION, NULL, error);
    if (keyring == NULL) return OO_SECRET_FAILED;
    GHashTable* attributes = oo_secret_attributes(service, account);
    GList* items = secret_service_search_sync(keyring, oo_secret_schema(), attributes, (SecretSearchFlags)(SECRET_SEARCH_UNLOCK | SECRET_SEARCH_LOAD_SECRETS), NULL, error);
    g_hash_table_unref(attributes);
    g_object_unref(keyring);
    if (*error != NULL) return OO_SECRET_FAILED;
    if (items == NULL) return OO_SECRET_ABSENT;
    *value = secret_item_get_secret((SecretItem*)items->data);
    if (*value != NULL) *label = secret_item_get_label((SecretItem*)items->data);
    g_list_free_full(items, g_object_unref);
    return *value != NULL ? OO_SECRET_FOUND : OO_SECRET_LOCKED;
}

// Stored in the default collection, in place of an item of the same service and account. False with no error: the
// person dismissed a prompt.
static inline gboolean oo_secret_store(const char* service, const char* account, const char* label, const void* bytes, gssize length, GError** error)
{
    GHashTable* attributes = oo_secret_attributes(service, account);
    SecretValue* value = secret_value_new((const gchar*)bytes, length, "application/octet-stream");
    gboolean stored = secret_password_storev_binary_sync(oo_secret_schema(), attributes, SECRET_COLLECTION_DEFAULT, label, value, NULL, error);
    secret_value_unref(value);
    g_hash_table_unref(attributes);
    return stored;
}

static inline void oo_secret_clear(const char* service, const char* account, GError** error)
{
    GHashTable* attributes = oo_secret_attributes(service, account);
    secret_password_clearv_sync(oo_secret_schema(), attributes, NULL, error);
    g_hash_table_unref(attributes);
}

typedef enum { OO_SECRET_NO_SERVICE, OO_SECRET_IS_LOCKED, OO_SECRET_CANCELLED, OO_SECRET_OTHER } OoSecretError;

// Why a call failed: no secret service to talk to (no bus, nobody answering to its name), a locked collection, a call
// given up, or anything else. A call that timed out is anything else: a service that is there and slow (a prompt left
// unanswered) is not a desktop without one.
static inline OoSecretError oo_secret_error_kind(const GError* error)
{
    if (g_error_matches(error, SECRET_ERROR, SECRET_ERROR_IS_LOCKED)) return OO_SECRET_IS_LOCKED;
    if (g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) return OO_SECRET_CANCELLED;
    if (g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_SERVICE_UNKNOWN) || g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_NAME_HAS_NO_OWNER) ||
        g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_UNKNOWN_OBJECT) || g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_DISCONNECTED) ||
        (error->domain == G_IO_ERROR && error->code != G_IO_ERROR_TIMED_OUT))
        return OO_SECRET_NO_SERVICE;
    return OO_SECRET_OTHER;
}
