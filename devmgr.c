//              ---- devmgr.c ----
// this source code (making up part of the devmgr engine)
// is copyright 2006 ScottNZ LTD, ALL RIGHTS RESERVED
// this code is covered by the BGL (BFOS Global License)

#include "sys/os.h"
#include "stdlib.h"
#include "string.h"
#include "extra/diag.h"
#include "devmgr/devmgr.h"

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

static u32 find_id(struct classname **names, size_t count, const char *name){
	for(size_t i = 0; i < count; i++){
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

// (returns 0 if there's no memory)
static u32 add_name(struct classname ***names, size_t *count, const char *name, u32 sub){
	u32 id = find_id(*names, *count, name);
	if(id != 0){
		return id;
	}
	size_t nlen = strlen(name);
	struct classname **more = realloc(*names, sizeof(struct classname *) * (*count + 1));
	if(more == NULL){
		return 0;
	}
	*names = more;
	struct classname *c = malloc(sizeof(struct classname) + nlen + 1);
	if(c == NULL){
		return 0;
	}
	c->id = ++d_system->uid;
	c->sub = sub;
	c->nlen = nlen;
	strcpy(c->name, name);
	more[(*count)++] = c;
	return c->id;
}

u32 bus_add(const char *name){
	return add_name(&d_system->busname, &d_system->bus_c, name, 0);
}

u32 sub_add(const char *name, u32 type){
	return add_name(&d_system->subname, &d_system->sub_c, name, type);
}

u32 type_add(const char *name){
	return add_name(&d_system->typename, &d_system->type_c, name, 0);
}

u32 driver_add(enum class_type type, u32 devclass, const char *name, cap_id cap){
	if(devclass == 0){
		return 0;
	}
	size_t nlen = strlen(name);
	struct driver **more = realloc(d_system->drivers, sizeof(struct driver *) * (d_system->drivers_c + 1));
	if(more == NULL){
		return 0;
	}
	d_system->drivers = more;
	struct driver *d = malloc(sizeof(struct driver) + nlen + 1);
	if(d == NULL){
		return 0;
	}
	d->id = ++d_system->uid;
	d->type = type;
	d->devclass = devclass;
	d->cap = cap;
	d->nlen = nlen;
	strcpy(d->name, name);
	more[d_system->drivers_c++] = d;
	return d->id;
}

bool check_drivid(u32 id, cap_id cap){
	for(size_t i = 0; i < d_system->drivers_c; i++){
		if(d_system->drivers[i]->id == id){
			return d_system->drivers[i]->cap.id == cap.id;
		}
	}
	return false;
}

u32 device_add(u32 busid, u32 busconn, u32 status){
	for(size_t i = 0; i < d_system->devices_c; i++){
		if(d_system->devices[i]->busconn == busconn && d_system->devices[i]->busid == busid){
			// (the driver for it would need to know about this)
			debug_printf("DevMgr: warning ignoring bus add device for existing device !!!!\n");
			return 0;
		}
	}
	struct device **more = realloc(d_system->devices, sizeof(struct device *) * (d_system->devices_c + 1));
	if(more == NULL){
		return 0;
	}
	d_system->devices = more;
	struct device *d = calloc(1, sizeof(struct device)); // (it has no class or driver yet)
	if(d == NULL){
		return 0;
	}
	d->id = ++d_system->uid;
	d->busconn = busconn;
	d->busid = busid;
	d->active = (status & DEVICE_ACTIVE) != 0;
	more[d_system->devices_c++] = d;
	return d->id;
}
