#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include <cstdio>
#include <cstring>
#include <fstream>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr char kBackupChannelName[] = "com.br.planeje/backup";
constexpr char kSqliteHeader[] = "SQLite format 3";
constexpr size_t kSqliteHeaderSize = 16;

bool CopyFileBytes(const std::string& src_path, const std::string& dst_path) {
  std::ifstream src(src_path, std::ios::binary);
  if (!src.is_open()) return false;

  std::ofstream dst(dst_path, std::ios::binary | std::ios::trunc);
  if (!dst.is_open()) return false;

  dst << src.rdbuf();
  dst.flush();
  return src.good() || src.eof() ? dst.good() : false;
}

bool IsValidSqliteFile(const std::string& path) {
  std::ifstream file(path, std::ios::binary);
  if (!file.is_open()) return false;

  char header[kSqliteHeaderSize];
  file.read(header, kSqliteHeaderSize);
  if (file.gcount() != static_cast<std::streamsize>(kSqliteHeaderSize)) {
    return false;
  }
  return std::memcmp(header, kSqliteHeader, kSqliteHeaderSize) == 0;
}

const gchar* GetDefaultDownloadsDir() {
  const gchar* dir = g_get_user_special_dir(G_USER_DIRECTORY_DOWNLOAD);
  if (dir != nullptr && g_file_test(dir, G_FILE_TEST_IS_DIR)) {
    return dir;
  }
  return g_get_home_dir();
}

FlMethodResponse* HandleSaveBackup(GtkWindow* parent_window, FlValue* args) {
  if (args == nullptr || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) {
    return FL_METHOD_RESPONSE(fl_method_error_response_new(
        "INVALID_ARGS", "Argumentos inválidos para salvar backup.", nullptr));
  }

  FlValue* file_name_val = fl_value_lookup_string(args, "fileName");
  FlValue* source_path_val = fl_value_lookup_string(args, "sourcePath");
  const gchar* file_name =
      (file_name_val != nullptr &&
       fl_value_get_type(file_name_val) == FL_VALUE_TYPE_STRING)
          ? fl_value_get_string(file_name_val)
          : "backup.db";
  const gchar* source_path =
      (source_path_val != nullptr &&
       fl_value_get_type(source_path_val) == FL_VALUE_TYPE_STRING)
          ? fl_value_get_string(source_path_val)
          : nullptr;

  if (source_path == nullptr || !g_file_test(source_path, G_FILE_TEST_IS_REGULAR)) {
    return FL_METHOD_RESPONSE(fl_method_error_response_new(
        "DB_NOT_FOUND", "Banco de dados não encontrado.", nullptr));
  }

  GtkWidget* dialog = gtk_file_chooser_dialog_new(
      "Salvar backup", parent_window, GTK_FILE_CHOOSER_ACTION_SAVE,
      "Cancelar", GTK_RESPONSE_CANCEL, "Salvar", GTK_RESPONSE_ACCEPT, nullptr);
  GtkFileChooser* chooser = GTK_FILE_CHOOSER(dialog);
  gtk_file_chooser_set_do_overwrite_confirmation(chooser, TRUE);
  gtk_file_chooser_set_current_folder(chooser, GetDefaultDownloadsDir());
  gtk_file_chooser_set_current_name(chooser, file_name);

  gint res = gtk_dialog_run(GTK_DIALOG(dialog));
  gchar* selected_path = nullptr;
  if (res == GTK_RESPONSE_ACCEPT) {
    selected_path = gtk_file_chooser_get_filename(chooser);
  }
  gtk_widget_destroy(dialog);

  if (selected_path == nullptr) {
    g_autoptr(FlValue) null_val = fl_value_new_null();
    return FL_METHOD_RESPONSE(fl_method_success_response_new(null_val));
  }

  std::string dst_path(selected_path);
  gchar* base_name = g_path_get_basename(selected_path);
  g_free(selected_path);

  if (!CopyFileBytes(source_path, dst_path)) {
    g_free(base_name);
    return FL_METHOD_RESPONSE(fl_method_error_response_new(
        "BACKUP_ERROR", "Erro ao copiar o banco de dados para o destino.",
        nullptr));
  }

  g_autoptr(FlValue) result = fl_value_new_map();
  fl_value_set_string_take(result, "uri", fl_value_new_string(dst_path.c_str()));
  fl_value_set_string_take(result, "name", fl_value_new_string(base_name));
  g_free(base_name);

  return FL_METHOD_RESPONSE(fl_method_success_response_new(result));
}

FlMethodResponse* HandlePickBackup(GtkWindow* parent_window) {
  GtkWidget* dialog = gtk_file_chooser_dialog_new(
      "Selecionar backup", parent_window, GTK_FILE_CHOOSER_ACTION_OPEN,
      "Cancelar", GTK_RESPONSE_CANCEL, "Selecionar", GTK_RESPONSE_ACCEPT,
      nullptr);
  GtkFileChooser* chooser = GTK_FILE_CHOOSER(dialog);
  gtk_file_chooser_set_current_folder(chooser, GetDefaultDownloadsDir());

  GtkFileFilter* db_filter = gtk_file_filter_new();
  gtk_file_filter_set_name(db_filter, "Banco de dados (*.db)");
  gtk_file_filter_add_pattern(db_filter, "*.db");
  gtk_file_chooser_add_filter(chooser, db_filter);

  GtkFileFilter* all_filter = gtk_file_filter_new();
  gtk_file_filter_set_name(all_filter, "Todos os arquivos");
  gtk_file_filter_add_pattern(all_filter, "*");
  gtk_file_chooser_add_filter(chooser, all_filter);

  gint res = gtk_dialog_run(GTK_DIALOG(dialog));
  gchar* selected_path = nullptr;
  if (res == GTK_RESPONSE_ACCEPT) {
    selected_path = gtk_file_chooser_get_filename(chooser);
  }
  gtk_widget_destroy(dialog);

  if (selected_path == nullptr) {
    g_autoptr(FlValue) null_val = fl_value_new_null();
    return FL_METHOD_RESPONSE(fl_method_success_response_new(null_val));
  }

  gchar* base_name = g_path_get_basename(selected_path);
  g_autoptr(FlValue) result = fl_value_new_map();
  fl_value_set_string_take(result, "uri", fl_value_new_string(selected_path));
  fl_value_set_string_take(result, "name", fl_value_new_string(base_name));
  g_free(selected_path);
  g_free(base_name);

  return FL_METHOD_RESPONSE(fl_method_success_response_new(result));
}

FlMethodResponse* HandleRestoreBackup(FlValue* args) {
  if (args == nullptr || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) {
    return FL_METHOD_RESPONSE(fl_method_error_response_new(
        "INVALID_ARGS", "Argumentos inválidos para restaurar backup.",
        nullptr));
  }

  FlValue* uri_val = fl_value_lookup_string(args, "uri");
  FlValue* target_val = fl_value_lookup_string(args, "targetPath");
  if (uri_val == nullptr || fl_value_get_type(uri_val) != FL_VALUE_TYPE_STRING ||
      target_val == nullptr ||
      fl_value_get_type(target_val) != FL_VALUE_TYPE_STRING) {
    return FL_METHOD_RESPONSE(fl_method_error_response_new(
        "INVALID_URI", "Arquivo ou destino de restauração inválido.", nullptr));
  }

  std::string src_path(fl_value_get_string(uri_val));
  std::string dst_path(fl_value_get_string(target_val));

  gchar* parent_dir = g_path_get_dirname(dst_path.c_str());
  g_mkdir_with_parents(parent_dir, 0755);
  g_free(parent_dir);

  std::string tmp_path = dst_path + ".restore_tmp";
  if (!CopyFileBytes(src_path, tmp_path)) {
    std::remove(tmp_path.c_str());
    return FL_METHOD_RESPONSE(fl_method_error_response_new(
        "READ_ERROR", "Não foi possível ler o arquivo selecionado.", nullptr));
  }

  if (!IsValidSqliteFile(tmp_path)) {
    std::remove(tmp_path.c_str());
    return FL_METHOD_RESPONSE(fl_method_error_response_new(
        "INVALID_DB",
        "O arquivo selecionado não é um banco de dados SQLite válido.",
        nullptr));
  }

  std::remove((dst_path + "-wal").c_str());
  std::remove((dst_path + "-shm").c_str());
  std::remove((dst_path + "-journal").c_str());
  std::remove(dst_path.c_str());

  if (std::rename(tmp_path.c_str(), dst_path.c_str()) != 0) {
    if (!CopyFileBytes(tmp_path, dst_path)) {
      std::remove(tmp_path.c_str());
      return FL_METHOD_RESPONSE(fl_method_error_response_new(
          "RESTORE_ERROR", "Erro ao substituir o banco de dados.", nullptr));
    }
    std::remove(tmp_path.c_str());
  }

  g_autoptr(FlValue) ok_val = fl_value_new_bool(TRUE);
  return FL_METHOD_RESPONSE(fl_method_success_response_new(ok_val));
}

FlMethodResponse* HandleDeleteBackup(FlValue* args) {
  bool deleted = false;
  if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
    FlValue* uri_val = fl_value_lookup_string(args, "uri");
    if (uri_val != nullptr &&
        fl_value_get_type(uri_val) == FL_VALUE_TYPE_STRING) {
      deleted = (std::remove(fl_value_get_string(uri_val)) == 0);
    }
  }
  g_autoptr(FlValue) val = fl_value_new_bool(deleted ? TRUE : FALSE);
  return FL_METHOD_RESPONSE(fl_method_success_response_new(val));
}

}  // namespace

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  FlMethodChannel* backup_channel;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void backup_method_call_cb(FlMethodChannel* channel,
                                  FlMethodCall* method_call,
                                  gpointer user_data) {
  GtkWindow* window = GTK_WINDOW(user_data);
  const gchar* method = fl_method_call_get_name(method_call);
  FlValue* args = fl_method_call_get_args(method_call);

  g_autoptr(FlMethodResponse) response = nullptr;
  if (std::strcmp(method, "saveBackup") == 0) {
    response = HandleSaveBackup(window, args);
  } else if (std::strcmp(method, "pickBackup") == 0) {
    response = HandlePickBackup(window);
  } else if (std::strcmp(method, "restoreBackup") == 0) {
    response = HandleRestoreBackup(args);
  } else if (std::strcmp(method, "deleteBackup") == 0) {
    response = HandleDeleteBackup(args);
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  fl_method_call_respond(method_call, response, nullptr);
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "Planeje");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "Planeje");
  }

  gtk_window_set_default_size(window, 900, 600);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlEngine* engine = fl_view_get_engine(view);
  self->backup_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(engine), kBackupChannelName,
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->backup_channel, backup_method_call_cb, window, nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_object(&self->backup_channel);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
