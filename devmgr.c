//              ---- devmgr.c ----
// this source code (making up part of the devmgr engine)
// is copyright 2006 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

#include "os/os.h"
#include "stdlib.h"
#include "string.h"
#include "extra/diag.h"

#include "devmgr_structs.h"

struct d_system *d_system;

bool init_structs(void){
	d_system = malloc(sizeof(struct d_system));
	if(d_system == NULL){
		debug_printf("DEVMGR: d_system failed\n");
		return false;
	}
	memset(d_system, 0, sizeof(struct d_system)); // (nothing in it)
	return true;
}

static u32 find_id(struct classname **names, int count, const char *name){
	for(int i = 0; i < count; i++){
		if(strcmp(name, names[i]->name) == 0){
			return names[i]->id;
		}
	}
	return 0;
}

u32 busid_find(const char *name){
	return find_id(d_system->busname, d_system->bus_c, name);
}

u32 subid_find(const char *name){
	return find_id(d_system->subname, d_system->sub_c, name);
}

u32 typeid_find(const char *name){
	return find_id(d_system->typename, d_system->type_c, name);
}
