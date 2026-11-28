open_project fm.gprj
set_option -use_sspi_as_gpio 1
set_option -place_option 2
set_option -route_option 2
run syn
run pnr
exit
