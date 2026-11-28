function ion_setup()
%ION_SETUP Add the folders used by ION-Decoding to the MATLAB path.
%   ION_SETUP adds the evaluation folder and the EMGlab routines needed for
%   spike detection and alignment. The EMGlab folders are appended to the
%   end of the path so that toolbox functions with the same name (CLUSTER,
%   ENVELOPE, CROSSCORR, ...) keep precedence.

root = fileparts(mfilename('fullpath'));
emglab = fullfile(root, 'emglab1.03');

add_folder(fullfile(root, 'evaluation'), '-begin');
add_folder(fullfile(emglab, 'highres'), '-end');
add_folder(fullfile(emglab, 'm files'), '-end');
end

function add_folder(folder, position)
on_path = any(strcmp(folder, strsplit(path, pathsep)));
if ~on_path
    addpath(folder, position);
end
end
