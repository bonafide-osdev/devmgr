#include "finder.h"
#include "devmgr/devmgr.h"
#include "diag.h"

namespace { struct hash_entry pci_bus = { "pci.bin", hash_str(0, "PCI bus"),
	{(pid_t)-1, (tid_t)-1}}; }
	
bool find_driver(hash_t id, struct hash_entry * entry) {
	// Hard-coded :-)
	// We can't add new drivers at runtime at the moment
	// We should probably use metakit... as said in entry.cc
	// this is a quick try at getting devmgr going
	
	if (id == hash_str(0, "PCI bus")) {
		*entry = pci_bus;
		return true;
	} else return false;
}
