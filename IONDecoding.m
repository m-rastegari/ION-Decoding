function varargout = IONDecoding(varargin)
%IONDECODING Interactive spike sorting with the ION-Decoding algorithm.
%   IONDECODING opens the graphical interface. Use "Load Data" to select a
%   MAT-file with the recording in a variable named DATA. The sampling rate
%   is read from a variable named FS (Hz) or SAMPLINGINTERVAL (ms) when
%   present; otherwise 24 kHz is assumed.
%
%   The reachability plot and the suggested cluster agents (SCAs) are shown
%   after loading. Either tick "Continue with SCAs results" to classify the
%   spikes with the suggested agents, or pick the agents by hand (click on
%   the reachability plot or use "Add SCA", then "Plot Cluster Agent") and
%   press "Classification".
%
%   See also SORT_SPIKES.

% Begin initialization code - DO NOT EDIT
gui_Singleton = 1;
gui_State = struct('gui_Name',       mfilename, ...
    'gui_Singleton',  gui_Singleton, ...
    'gui_OpeningFcn', @IONDecoding_OpeningFcn, ...
    'gui_OutputFcn',  @IONDecoding_OutputFcn, ...
    'gui_LayoutFcn',  [] , ...
    'gui_Callback',   []);
if nargin && ischar(varargin{1})
    gui_State.gui_Callback = str2func(varargin{1});
end

if nargout
    [varargout{1:nargout}] = gui_mainfcn(gui_State, varargin{:});
else
    gui_mainfcn(gui_State, varargin{:});
end
% End initialization code - DO NOT EDIT


% --- Executes just before IONDecoding is made visible.
function IONDecoding_OpeningFcn(hObject, ~, handles, varargin)
% adding the EMGlab folders to the path
ion_setup();
set(hObject, 'Name', 'ION-Decoding');

% initial values
handles.output = hObject;
handles.data = [];
handles.fs = 24000;
handles.file_name = '';
handles = reset_state(handles);
label_axes(handles);

guidata(hObject, handles);


% --- Outputs from this function are returned to the command line.
function varargout = IONDecoding_OutputFcn(~, ~, handles)
set(handles.TBLdata, 'Data', cell(1,1));
set(handles.TBLca, 'Data', cell(1,1));
varargout{1} = handles.output;


%% Loading and sorting

% --- Executes on button press in PBload.
function PBload_Callback(hObject, ~, handles)
% loading data
[file, folder] = uigetfile({'*.mat', 'MAT-files (*.mat)'}, 'Select a recording');
if isequal(file, 0)
    return
end

try
    [data, fs] = read_recording(fullfile(folder, file));
catch err
    errordlg(err.message, 'ION-Decoding', 'modal');
    return
end

% the other windows of the program are closed and the previous results
% are cleared
close_child_figures();
handles = reset_view(handles);
handles.data = data;
handles.fs = fs;
handles.file_name = file;
set(handles.TXTload, 'String', ['Data name : ' file]);
set(handles.EBnewsignal, 'String', '0');

% doing spike sorting
handles = run_sorting(handles, data);
guidata(hObject, handles);


% --- Executes on button press in PBapply.
function PBapply_Callback(hObject, ~, handles)
% Sort only the first part of the recording. A duration of 0 (or an empty
% box) sorts the whole recording again.
if isempty(handles.data)
    return
end

duration = str2double(get(handles.EBnewsignal, 'String'));
total = (numel(handles.data) - 1) / handles.fs;
if isnan(duration) || duration == 0
    n_samples = numel(handles.data);
elseif duration < 5
    errordlg('The duration must be at least 5 seconds.', 'ION-Decoding', 'modal');
    return
elseif duration > total
    errordlg(sprintf('The duration is out of range (the recording is %.1f s long).', total), ...
        'ION-Decoding', 'modal');
    return
else
    n_samples = round(duration * handles.fs);
end

close_child_figures();
handles = reset_view(handles);
handles = run_sorting(handles, handles.data(1:n_samples));
guidata(hObject, handles);


function [data, fs] = read_recording(file)
% Reads the recording (variable DATA) and its sampling rate from a MAT-file.
% 24 kHz is used when the file does not have the sampling rate.
[~, name, ext] = fileparts(file);
info = whos('-file', file);
vars = {info.name};
if ~ismember('data', vars)
    error('%s does not contain a variable named "data".', [name ext]);
end

rate_vars = intersect({'fs', 'Fs', 'sr', 'samplingInterval'}, vars, 'stable');
s = load(file, 'data', rate_vars{:});
data = double(s.data(:)).';

if isfield(s, 'fs')
    fs = double(s.fs);
elseif isfield(s, 'Fs')
    fs = double(s.Fs);
elseif isfield(s, 'sr')
    fs = double(s.sr);
elseif isfield(s, 'samplingInterval')
    fs = 1000 / double(s.samplingInterval);
else
    fs = 24000;
end


function handles = run_sorting(handles, data)
% Sorts the data and shows the filtered data, the reachability plot and the
% detected spikes.
cleanup = busy(handles.mainfig); %#ok<NASGU>
try
    result = sort_spikes(data, handles.fs);
catch err
    errordlg(err.message, 'ION-Decoding', 'modal');
    return
end
handles.result = result;

% filtered data plot with the threshold
ax = handles.filtdplot;
plot(ax, result.time, result.filtered);
hold(ax, 'on');
plot(ax, [0 result.time(end)], [1 1] * result.threshold, '*-r', 'LineWidth', 1);
plot(ax, [0 result.time(end)], -[1 1] * result.threshold, '*-r', 'LineWidth', 1);
hold(ax, 'off');

% reachability plot, the SCAs are shown with red stars
ax = handles.AXrdplot;
rd = result.RD(result.order);
plot(ax, rd, 'LineWidth', 1);
hold(ax, 'on');
plot(ax, result.agents, rd(result.agents), 'r*');
hold(ax, 'off');

show_all_spikes(handles);
label_axes(handles);

% suggested cluster agents
set(handles.TBLdata, 'Data', result.agents);
set([handles.TBLdata, handles.text19, handles.PBadd, handles.SCAcheckbox, ...
    handles.PBps, handles.TXTrsd, handles.EBnewsignal, handles.PBapply], 'Visible', 'on');

if isempty(result.agents)
    warndlg('No cluster agents were found in the reachability plot.', 'ION-Decoding');
end


%% Choosing the cluster agents

% --- Executes on button press in SCAcheckbox.
function SCAcheckbox_Callback(hObject, ~, handles)
if isempty(handles.result)
    set(hObject, 'Value', 0);
    return
end

manual_controls = [handles.PBclusteragent, handles.PBeidt, ...
    handles.PBcorrelatiion, handles.PBadd];

if get(hObject, 'Value')
    % continue with the SCAs results
    if isempty(handles.result.agents)
        set(hObject, 'Value', 0);
        errordlg('There are no suggested cluster agents.', 'ION-Decoding', 'modal');
        return
    end
    set(manual_controls, 'Visible', 'off');
    set([handles.PBapplyca, handles.PBfigs, handles.figpanel], 'Visible', 'off');
    set(handles.PBplotcluster, 'Visible', 'on');
    set(handles.EBclusteragent, 'String', '0');
    clear_agent_axes(handles);

    handles.agents = handles.result.agents;
    update_agent_table(handles);
    handles = classify(handles);
else
    % back to the manual selection of the cluster agents
    close_child_figures();
    set(handles.PBplotcluster, 'Visible', 'off');
    set(manual_controls, 'Visible', 'on');
    set(handles.EBclusteragent, 'String', '0');

    handles.agents = [];
    update_agent_table(handles);
    handles = clear_results(handles);
    show_all_spikes(handles);
end
guidata(hObject, handles);


% --- Executes on button press in PBadd.
function PBadd_Callback(hObject, ~, handles)
% Step through the suggested cluster agents.
if isempty(handles.result)
    return
end
sca = handles.result.agents;
if handles.next_sca >= numel(sca)
    msgbox('That was the last SCA.', 'ION-Decoding');
    return
end
handles.next_sca = handles.next_sca + 1;
set(handles.EBclusteragent, 'String', num2str(sca(handles.next_sca)));
guidata(hObject, handles);


% --- Executes on mouse press over figure background, over a disabled or
% --- inactive control, or over an axes background.
function mainfig_WindowButtonDownFcn(~, ~, handles)
% Clicking on the reachability plot selects the spike under the cursor.
if isempty(handles.result) || strcmp(get(handles.mainpanel, 'Visible'), 'off')
    return
end
ax = handles.AXrdplot;
point = get(ax, 'CurrentPoint');
x = point(1, 1);
y = point(1, 2);
% only the clicks inside the reachability plot are used
xl = xlim(ax);
yl = ylim(ax);
if x < xl(1) || x > xl(2) || y < yl(1) || y > yl(2)
    return
end
n_spikes = numel(handles.result.order);
set(handles.EBclusteragent, 'String', num2str(min(max(round(x), 1), n_spikes)));


% --- Executes on mouse press over axes background.
function AXrdplot_ButtonDownFcn(~, ~, ~)
% Clicks on the reachability plot are handled by mainfig_WindowButtonDownFcn.


% --- Executes on button press in PBclusteragent.
function PBclusteragent_Callback(hObject, ~, handles)
if isempty(handles.result)
    return
end
agent = read_agent(handles);
if isempty(agent)
    return
end
% the new cluster agent is added to the table and plotted
handles.agents(end + 1) = agent;
update_agent_table(handles);
plot_agents(handles);
set([handles.PBfigs, handles.figpanel], 'Visible', 'on');
guidata(hObject, handles);


% --- Executes on button press in PBplotcluster.
function PBplotcluster_Callback(~, ~, handles)
if isempty(handles.result)
    return
end
agent = read_agent(handles);
if isempty(agent)
    return
end
child_figure('ION-Decoding : Spike Plot', 'spike');
plot(handles.result.spikes(:, handles.result.order(agent)));
title(sprintf('Spike number : %d', agent));
xlabel('Sample');
ylabel('Amplitude');


% --- Executes on button press in PBeidt.
function PBeidt_Callback(~, ~, handles)
if isempty(handles.result)
    return
end
set(handles.TBLca, 'ColumnEditable', true);
set(handles.PBapplyca, 'Visible', 'on');


% --- Executes on button press in PBapplyca.
function PBapplyca_Callback(hObject, ~, handles)
% Apply the edits made in the table of cluster agents. Agents set to 0 are
% removed.
if isempty(handles.result)
    return
end
values = get(handles.TBLca, 'Data');
if iscell(values)
    values = cellfun(@to_number, values);
end
values = values(:)';
values(isnan(values) | values == 0) = [];

n_spikes = numel(handles.result.order);
if any(values < 1 | values > n_spikes | values ~= round(values))
    errordlg(sprintf('Cluster agents must be integers between 1 and %d.', n_spikes), ...
        'ION-Decoding', 'modal');
    return
end

handles.agents = values;
update_agent_table(handles);
plot_agents(handles);
set(handles.TBLca, 'ColumnEditable', false);
set(handles.PBapplyca, 'Visible', 'off');
guidata(hObject, handles);


function agent = read_agent(handles)
% Reads the cluster agent from the edit box and checks it.
agent = str2double(get(handles.EBclusteragent, 'String'));
n_spikes = numel(handles.result.order);
if isnan(agent) || agent < 1 || agent > n_spikes || agent ~= round(agent)
    errordlg(sprintf('There is no such cluster agent. Enter a number between 1 and %d.', n_spikes), ...
        'ION-Decoding', 'modal');
    agent = [];
end


function update_agent_table(handles)
% Table of the selected cluster agents.
if isempty(handles.agents)
    set(handles.TBLca, 'Data', cell(1,1));
else
    set(handles.TBLca, 'Data', num2cell(handles.agents(:)));
end


function v = to_number(c)
% Value of an edited table cell.
if isnumeric(c) && isscalar(c)
    v = double(c);
elseif ischar(c) || isstring(c)
    v = str2double(c);
else
    v = NaN;
end


%% Classification and results

% --- Executes on button press in PBcorrelatiion.
function PBcorrelatiion_Callback(hObject, ~, handles)
if isempty(handles.result)
    return
end
if isempty(handles.agents)
    errordlg('You have not selected any cluster agent.', 'ION-Decoding', 'modal');
    return
end
handles = classify(handles);
guidata(hObject, handles);


function handles = classify(handles)
% Classifies the spikes with the selected cluster agents and shows the
% results.
cleanup = busy(handles.mainfig); %#ok<NASGU>
result = handles.result;

% doing classification
templates = result.spikes(:, result.order(handles.agents));
handles.labels = classify_spikes(result.spikes, templates);

% estimate firing rates
handles.firing_rates = firing_rates(result.spike_times, handles.labels, numel(handles.agents));

% number of detected neurons
set(handles.EBndn, 'String', num2str(numel(handles.agents)));
set([handles.TXTndn, handles.EBndn, handles.PBsave, handles.PBprint, handles.PBhp, ...
    handles.PBpssplot, handles.PBpnssplot, handles.PBnssplot], 'Visible', 'on');

show_clusters(handles);
show_templates(handles);


function handles = clear_results(handles)
% Clears the classification results.
handles.labels = [];
handles.firing_rates = [];
set(handles.EBndn, 'String', '');
set([handles.TXTndn, handles.EBndn, handles.PBsave, handles.PBprint, handles.PBhp, ...
    handles.PBpssplot, handles.PBpnssplot, handles.PBnssplot], 'Visible', 'off');
for ax = cluster_axes(handles)
    cla(ax, 'reset');
end


function show_clusters(handles)
% Clusters 0-3 are shown in the main window; all clusters are shown in a
% separate window when there are more.
axes_list = cluster_axes(handles);
n_clusters = numel(handles.agents);
for k = 0:numel(axes_list) - 1
    cla(axes_list(k + 1), 'reset');
    if k <= n_clusters
        plot_cluster(axes_list(k + 1), handles, k);
    end
end

if n_clusters >= numel(axes_list)
    fig = child_figure('ION-Decoding : Cluster Plots', 'clusters');
    layout = tiledlayout(fig, 'flow', 'TileSpacing', 'compact');
    for k = 0:n_clusters
        plot_cluster(nexttile(layout), handles, k);
    end
end


function plot_cluster(ax, handles, k)
% Spikes of cluster K with its cluster agent in black. Cluster 0 is the
% unclassified spikes.
result = handles.result;
in_cluster = handles.labels == k;
if k == 0
    plot(ax, result.spikes(:, in_cluster), 'k');
else
    plot(ax, result.spikes(:, in_cluster), 'Color', cluster_color(k));
    hold(ax, 'on');
    plot(ax, result.spikes(:, result.order(handles.agents(k))), 'k', 'LineWidth', 2);
    hold(ax, 'off');
end
title(ax, sprintf('Cluster %d, #%d', k, nnz(in_cluster)));


function ax = cluster_axes(handles)
% Axes of the Clusters panel.
ax = [handles.axes97, handles.axes98, handles.axes99, handles.axes100];


% --- Executes on button press in PBhp.
function PBhp_Callback(~, ~, handles)
% Waveforms and inter-spike interval histograms of every cluster, twelve
% clusters per window.
if isempty(handles.labels)
    return
end
per_figure = 12;
n_clusters = numel(handles.agents);
spike_times = handles.result.spike_times;

for first = 0:per_figure:n_clusters
    part = first / per_figure + 1;
    name = 'ION-Decoding : Detailed Plots';
    if part > 1
        name = sprintf('%s, Part %d', name, part);
    end
    fig = child_figure(name, sprintf('details%d', part));
    layout = tiledlayout(fig, 3, 8, 'TileSpacing', 'compact');

    for k = first:min(first + per_figure - 1, n_clusters)
        plot_cluster(nexttile(layout), handles, k);
        ax = nexttile(layout);
        % inter-spike interval histogram
        isi = diff(spike_times(handles.labels == k));
        if ~isempty(isi)
            histogram(ax, isi);
        end
        xlabel(ax, sprintf('ISI of cluster %d (s)', k));
    end
end


%% Spike plot views

% --- Executes on button press in PBpssplot.
function PBpssplot_Callback(~, ~, handles)
show_all_spikes(handles);


% --- Executes on button press in PBnssplot.
function PBnssplot_Callback(~, ~, handles)
show_templates(handles);


% --- Executes on button press in PBpnssplot.
function PBpnssplot_Callback(~, ~, handles)
show_classified_spikes(handles);


function show_all_spikes(handles)
% All the detected spikes.
ax = handles.AXssplot;
cla(ax, 'reset');
if ~isempty(handles.result)
    plot(ax, handles.result.spikes);
end
label_spike_axes(ax);


function show_templates(handles)
% Cluster agents, with the colours of their clusters.
ax = handles.AXssplot;
cla(ax, 'reset');
hold(ax, 'on');
for k = 1:numel(handles.agents)
    template = handles.result.spikes(:, handles.result.order(handles.agents(k)));
    plot(ax, template, 'LineWidth', 2, 'Color', cluster_color(k));
end
hold(ax, 'off');
label_spike_axes(ax);


function show_classified_spikes(handles)
% Classified spikes, with the colours of their clusters.
ax = handles.AXssplot;
cla(ax, 'reset');
hold(ax, 'on');
for k = 1:numel(handles.agents)
    plot(ax, handles.result.spikes(:, handles.labels == k), 'Color', cluster_color(k));
end
hold(ax, 'off');
label_spike_axes(ax);


% --- Executes on button press in PBps.
function PBps_Callback(~, ~, handles)
if isempty(handles.result)
    return
end
child_figure('ION-Decoding : Separate RD Plot', 'rd');
plot(handles.result.RD(handles.result.order));
xlabel('Order');
ylabel('Reachability distance');
title('Reachability Plot');


%% Cluster agent figures

function plot_agents(handles)
% The first 20 cluster agents are plotted in the Figures panel and the rest
% in a separate window.
clear_agent_axes(handles);
n_axes = 20;
agents = handles.agents;

for k = 1:min(numel(agents), n_axes)
    plot_agent(handles.(sprintf('axes%d', 10 + k)), handles, agents(k));
end

if numel(agents) > n_axes
    fig = child_figure('ION-Decoding : Cluster Agents, Part 2', 'agents');
    layout = tiledlayout(fig, 'flow', 'TileSpacing', 'compact');
    for k = n_axes + 1:numel(agents)
        plot_agent(nexttile(layout), handles, agents(k));
    end
end


function plot_agent(ax, handles, agent)
% Spike of a cluster agent.
set(ax, 'Visible', 'on');
plot(ax, handles.result.spikes(:, handles.result.order(agent)));
title(ax, sprintf('Spike number : %d', agent));


function clear_agent_axes(handles)
% Clears the plots of the cluster agents.
for k = 11:30
    ax = handles.(sprintf('axes%d', k));
    cla(ax, 'reset');
    set(ax, 'Visible', 'off');
end
close_child_figures('agents');


%% Saving and printing

% --------------------------------------------------------------------
function PBsave_ClickedCallback(~, ~, handles)
% saving the results
if isempty(handles.labels)
    return
end
[~, base] = fileparts(handles.file_name);
[file, folder] = uiputfile({'*.mat', 'MAT-files (*.mat)'}, 'Save results as', ...
    [base '_sorted.mat']);
if isequal(file, 0)
    return
end

results.FR = handles.firing_rates;
results.spike_times = handles.result.spike_times;
results.labels = handles.labels(:);
results.agents = handles.agents;
results.fs = handles.fs;
results.data_file = handles.file_name;
save(fullfile(folder, file), '-struct', 'results');


% --------------------------------------------------------------------
function PBprint_ClickedCallback(~, ~, handles)
printdlg(handles.mainfig);


%% Panels

% --- Executes on button press in PBss.
function PBss_Callback(~, ~, handles)
set(handles.mainpanel, 'Visible', 'on');
set(handles.figpanel, 'Visible', 'off');


% --- Executes on button press in PBfigs.
function PBfigs_Callback(~, ~, handles)
set(handles.mainpanel, 'Visible', 'off');
set(handles.figpanel, 'Visible', 'on');


%% Edit boxes

function EBclusteragent_Callback(~, ~, ~)
% the value is read when a button is pressed


% --- Executes during object creation, after setting all properties.
function EBclusteragent_CreateFcn(hObject, ~, ~)
white_background(hObject);


function EBnewsignal_Callback(~, ~, ~)
% the value is read when Apply is pressed


% --- Executes during object creation, after setting all properties.
function EBnewsignal_CreateFcn(hObject, ~, ~)
white_background(hObject);


function EBndn_Callback(~, ~, ~)
% shows the number of detected neurons only


% --- Executes during object creation, after setting all properties.
function EBndn_CreateFcn(hObject, ~, ~)
white_background(hObject);


function white_background(hObject)
% Edit controls usually have a white background on Windows.
if ispc && isequal(get(hObject, 'BackgroundColor'), get(0, 'defaultUicontrolBackgroundColor'))
    set(hObject, 'BackgroundColor', 'white');
end


%% Helpers

function handles = reset_state(handles)
% Results of the current recording.
handles.result = [];
handles.agents = [];
handles.labels = [];
handles.firing_rates = [];
handles.next_sca = 0;


function handles = reset_view(handles)
% Clear all results while keeping the loaded recording.
handles = reset_state(handles);

set(handles.SCAcheckbox, 'Value', 0);
set([handles.SCAcheckbox, handles.PBfigs, handles.figpanel, handles.PBapplyca, ...
    handles.TBLdata, handles.text19, handles.PBadd, handles.PBplotcluster], 'Visible', 'off');
set([handles.PBclusteragent, handles.PBeidt, handles.PBcorrelatiion], 'Visible', 'on');
set(handles.mainpanel, 'Visible', 'on');
set(handles.EBclusteragent, 'String', '0');
set(handles.TBLdata, 'Data', []);
set(handles.TBLca, 'ColumnEditable', false);
update_agent_table(handles);

handles = clear_results(handles);
clear_agent_axes(handles);
for ax = [handles.filtdplot, handles.AXrdplot, handles.AXssplot]
    cla(ax, 'reset');
end
label_axes(handles);


function label_axes(handles)
% Axis labels of the main window.
xlabel(handles.filtdplot, 'Time (s)');
ylabel(handles.filtdplot, 'Amplitude');
xlabel(handles.AXrdplot, 'Order');
ylabel(handles.AXrdplot, 'RD');
label_spike_axes(handles.AXssplot);


function label_spike_axes(ax)
xlabel(ax, 'Sample');
ylabel(ax, 'Amplitude');


function c = cluster_color(k)
% Colour of cluster K.
colors = [0 0.8 0.8; 1 0.4 0.9; 1 0.6 0; 0.6 0.2 0.7; 0.6 0.3 0; ...
    0.6 0.6 0; 0.7 0.8 1; 0.3 0.7 0.7; 1 0.1 0.2; 0.9 0.7 1; ...
    0.6 0.3 0.3; 0.8 0.9 0; 0.8 1 0.7; 0.5 0.5 0.5; 0.9 0.5 0; ...
    0.9 0.5 0.7; 0 0.3 0.9; 0.9 0.8 0.7; 0.7 0.3 0.4; 0 0.4 0.1];
c = colors(mod(k - 1, size(colors, 1)) + 1, :);


function fig = child_figure(name, kind)
% Open a window that belongs to the interface. A window of the same kind
% that is already open is replaced.
close_child_figures(kind);
fig = figure('Name', name, 'NumberTitle', 'off', 'Tag', ['IONDecoding:' kind]);


function close_child_figures(kind)
figs = findall(groot, 'Type', 'figure');
tags = get(figs, {'Tag'});
if nargin == 0
    match = startsWith(tags, 'IONDecoding:');
else
    match = strcmp(tags, ['IONDecoding:' kind]);
end
delete(figs(match));


function cleanup = busy(fig)
% Shows the watch pointer until CLEANUP is cleared.
set(fig, 'Pointer', 'watch');
drawnow;
cleanup = onCleanup(@() restore_pointer(fig));


function restore_pointer(fig)
if isgraphics(fig)
    set(fig, 'Pointer', 'arrow');
end
