#include "core/file_names.h"

#include <strings.h>

namespace pqk {

std::string replaceExtension(const std::string& name, const std::string& ext,
                             const std::vector<std::string>& known) {
  const auto dot = name.rfind('.');
  if (dot != std::string::npos) {
    const std::string current = name.substr(dot + 1);
    for (const auto& k : known) {
      if (strcasecmp(current.c_str(), k.c_str()) == 0) return name.substr(0, dot + 1) + ext;
    }
  }
  return name + "." + ext;
}

}  // namespace pqk
