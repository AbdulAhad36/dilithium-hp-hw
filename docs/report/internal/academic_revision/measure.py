"""Passive observation of the existing tb_main in a private work directory."""
from pathlib import Path
import subprocess,hashlib,os
out=Path(__file__).resolve().parent/'measure'
repo=out.parents[4]
sim=repo/'sim/dilithium'
out.mkdir(exist_ok=True)
old=(sim/'work_guard/core_area/comparison/tb_main_profile.sv').read_text()
obs=old[old.index('  int engine_keccak,'):old.index('  // Optional scheduling audit:')]
obs+=r'''
  integer traces;
  initial traces=$fopen("timeline.txt","w");
  always @(posedge clk) begin
    if(!rst && busy_o && !done_valid_o)
      $fdisplay(traces,"%0d %0d %b%b%b%b%b%b%b", serial,cycles-start_cycle,
          dut.datapath.hash_sampler.engine.hash_busy,
          |dut.datapath.hash_sampler.engine.sample.active_o,
          !dut.response.ntt.ready && !dut.response.ntt.done_valid,
          (!dut.response.poly_process.ready && !dut.response.poly_process.done_valid) || !dut.datapath.process_path.hint_idle_o,
          key_valid_o && key_ready_i,signature_valid_o && signature_ready_i, dut.datapath.hash_sampler.engine.bridge_pop);
  end
'''
main=(repo/'tb/tb_dilithium/tb_main.sv').read_text()
assert main.count('  // Optional scheduling audit:')==1
main=main.replace('  // Optional scheduling audit:',obs+'  // Optional scheduling audit:').replace('      case_cycles = cycles - start_cycle;', '''      case_cycles = cycles - start_cycle;
      $display("COMPARE_BLOCK_CLOCKS %s %0d %0d %0d %0d %0d", case_label,
               case_cycles, engine_keccak, engine_ntt, engine_sampler, engine_process);''')
(out/'tb_main_profile.sv').write_text(main)
script=(sim/'work_guard/core_area/comparison/profile.do').read_text()
script=script.replace('set repo [file normalize ../../../../..]', 'set repo [file normalize {'+repo.as_posix()+'}]').replace('$repo quartus dilithium','$repo FPGA Quartus dilithium').replace(' +DILITHIUM_DATA_DIR=', ' +SCHEDULE_AUDIT +SIGN_SCHEDULE_AUDIT +DILITHIUM_DATA_DIR=')
script='\n'.join(s for s in script.splitlines() if '+define+XILINX' not in s)
(out/'profile.do').write_text(script)
with (out/'source.txt').open('w') as f:
 for p in sorted((repo/'src').rglob('*.sv'))+[repo/'tb/tb_dilithium/tb_main.sv',out/'tb_main_profile.sv',out/'profile.do']:
  print(hashlib.sha256(p.read_bytes()).hexdigest(),p.relative_to(repo),file=f)
subprocess.run(['C:/questasim64_2024.1/win64/vsim.exe','-c','-l','profile.log','-do','profile.do'],cwd=out,check=True)
