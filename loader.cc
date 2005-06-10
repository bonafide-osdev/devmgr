// This code is, as far as I can see, entirely C :-/

#include "loader.h"
#include "os.h"
#include "string.h"
#include "diag.h"
#include "elfload.h"

namespace { thread_num invalid = {(pid_t)-1, (tid_t)-1}; }

thread_num load_driver(const char * name) {
	// Look for this driver...
	size_t i = 0;
	char aname[16];
	size_t size;
	void * area;
	thread_num newt;
	
	while (get_module_name(i, aname, 16, &size)) {
		if (strcmp(name, aname) == 0) {
			
			area = virt_alloc(size);
			if (!area) {
				dprintf("Out of memory\n");
				return invalid;
			}
			
			if (!map_module(i, area, size)) {
				dprintf("Map failed\n");
				virt_free(area, size);
				return invalid;
			}
			
			if (elfload_ipc((char *)area, size, &newt) != CODE_ELF_OK) {
				dprintf("Load failed\n");
				virt_free(area, size);
				return invalid;
			}
			
			virt_free(area, size);
			return newt;
		}
		
		i++;
	}

	// See if it's already loaded (in case nothing is ELF: the kernel gives the
	// modules it starts their names as IPC names)
	newt = find_ipc_name(name);

	if (newt.pid == invalid.pid) {
		dprintf("Couldn't find driver %s\n", name);
		return invalid;
	} else return newt;
}
