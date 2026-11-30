// A troca da extensão do nome quando o filtro da janela de salvar muda (C2).
#include "core/file_names.h"

#include <gtest/gtest.h>

using namespace pqk;

namespace {
const std::vector<std::string> kConhecidas = {"odt", "docx"};
}

TEST(FileNames, TrocaAExtensaoConhecida) {
  EXPECT_EQ(replaceExtension("Sem título.odt", "docx", kConhecidas), "Sem título.docx");
  EXPECT_EQ(replaceExtension("a.DOCX", "odt", kConhecidas), "a.odt");
  EXPECT_EQ(replaceExtension("a.b.odt", "docx", kConhecidas), "a.b.docx");
}

TEST(FileNames, SemExtensaoOuDesconhecidaAcrescenta) {
  EXPECT_EQ(replaceExtension("a", "docx", kConhecidas), "a.docx");
  EXPECT_EQ(replaceExtension("a.final", "docx", kConhecidas), "a.final.docx");
  // Como no Dart: ".odt" sozinho é a extensão (o GTK não deixa nome vazio).
  EXPECT_EQ(replaceExtension(".odt", "docx", kConhecidas), ".docx");
  EXPECT_EQ(replaceExtension("", "odt", kConhecidas), ".odt");
}
