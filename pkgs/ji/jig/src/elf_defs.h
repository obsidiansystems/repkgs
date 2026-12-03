// The part of <elf.h> elf_fixup.cc uses, for build machines without it (Windows). Values and
// layouts are the ELF gABI's, so they match <elf.h> wherever both exist.
#pragma once

#ifdef __has_include
#if __has_include(<elf.h>)
#include <elf.h>
#define JIG_HAVE_ELF_H 1
#endif
#endif

#ifndef JIG_HAVE_ELF_H

#include <cstdint>

// NOLINTBEGIN(cppcoreguidelines-macro-usage,modernize-macro-to-enum): <elf.h>'s own spelling

using Elf64_Half = std::uint16_t;
using Elf64_Word = std::uint32_t;
using Elf64_Sword = std::int32_t;
using Elf64_Xword = std::uint64_t;
using Elf64_Sxword = std::int64_t;
using Elf64_Addr = std::uint64_t;
using Elf64_Off = std::uint64_t;
using Elf64_Section = std::uint16_t;

#define EI_NIDENT 16
#define ELFMAG "\177ELF"
#define SELFMAG 4
#define EI_CLASS 4
#define EI_DATA 5
#define ELFCLASS64 2
#define ELFDATA2LSB 1
#define ET_EXEC 2
#define ET_DYN 3
#define PT_NULL 0
#define PT_LOAD 1
#define PT_INTERP 3
#define SHT_NOBITS 8
#define SHT_DYNAMIC 6
#define SHT_DYNSYM 11
#define DT_NULL 0
#define DT_NEEDED 1
#define DT_RPATH 15
#define DT_RUNPATH 29
#define DT_VERNEED 0x6ffffffe
#define SHT_GNU_verneed 0x6ffffffe

// NOLINTEND(cppcoreguidelines-macro-usage,modernize-macro-to-enum)

struct Elf64_Ehdr {
  unsigned char e_ident[EI_NIDENT];  // NOLINT(modernize-avoid-c-arrays)
  Elf64_Half e_type;
  Elf64_Half e_machine;
  Elf64_Word e_version;
  Elf64_Addr e_entry;
  Elf64_Off e_phoff;
  Elf64_Off e_shoff;
  Elf64_Word e_flags;
  Elf64_Half e_ehsize;
  Elf64_Half e_phentsize;
  Elf64_Half e_phnum;
  Elf64_Half e_shentsize;
  Elf64_Half e_shnum;
  Elf64_Half e_shstrndx;
};

struct Elf64_Phdr {
  Elf64_Word p_type;
  Elf64_Word p_flags;
  Elf64_Off p_offset;
  Elf64_Addr p_vaddr;
  Elf64_Addr p_paddr;
  Elf64_Xword p_filesz;
  Elf64_Xword p_memsz;
  Elf64_Xword p_align;
};

struct Elf64_Shdr {
  Elf64_Word sh_name;
  Elf64_Word sh_type;
  Elf64_Xword sh_flags;
  Elf64_Addr sh_addr;
  Elf64_Off sh_offset;
  Elf64_Xword sh_size;
  Elf64_Word sh_link;
  Elf64_Word sh_info;
  Elf64_Xword sh_addralign;
  Elf64_Xword sh_entsize;
};

struct Elf64_Sym {
  Elf64_Word st_name;
  unsigned char st_info;
  unsigned char st_other;
  Elf64_Section st_shndx;
  Elf64_Addr st_value;
  Elf64_Xword st_size;
};

struct Elf64_Dyn {
  Elf64_Sxword d_tag;
  union {
    Elf64_Xword d_val;
    Elf64_Addr d_ptr;
  } d_un;
};

struct Elf64_Verneed {
  Elf64_Half vn_version;
  Elf64_Half vn_cnt;
  Elf64_Word vn_file;
  Elf64_Word vn_aux;
  Elf64_Word vn_next;
};

// the gABI sizes, which the file layout fixes
static_assert(sizeof(Elf64_Ehdr) == 64 && sizeof(Elf64_Phdr) == 56 && sizeof(Elf64_Shdr) == 64);
static_assert(sizeof(Elf64_Sym) == 24 && sizeof(Elf64_Dyn) == 16 && sizeof(Elf64_Verneed) == 16);

#endif
